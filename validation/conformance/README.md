# Validation Conformance

Fixtures that pin the profile pattern's machine-checkable guarantees. The derivation layer has an
oracle in `derivation/conformance/` (what must be *inferred*); this directory is its validation-side
counterpart (what must *fail*, and what must conform).

Validation has a nastier failure mode than derivation: when shape targeting breaks — subclass axioms
missing from the data graph, implicit class targets going inert on a different engine, a rule harness
change — the result is *fewer violations*, which looks identical to a clean model. The only way to
detect that is a fixture that must fail. Everything here is **test data — never load any of it into a
working repository.**

## Files

| path | role |
|---|---|
| `fixture-profile-shapes.ttl` | **frozen** test TBox + shapes: `fix:Alpha` (profile of BusinessActor, open attribute `alphaCode`) and `fix:Beta` (sub-profile, fixed attribute `betaKind` = `"beta"`). Load into the shapes graph AND the data graph. |
| `fixture-profile-data.ttl` | probe instances + the `betaKind` materialization rule (standalone `sh:SPARQLRule`). Data graph only — rules stay out of the shapes graph. |
| `fixture-profile-materialized.ttl` | oracle: the exact triples the rule must produce. |
| `fixture-profile-expected.ttl` | oracle: the exact violations the SHACL report must contain, matched on (focusNode, resultPath, sourceConstraintComponent). |
| `fixture-pattern-bad.ttl` | deliberately malformed profile *definitions*, one meta-shape violation each. Data graph for a meta-validation run. |
| `fixture-pattern-expected.ttl` | oracle: the exact meta-shape violations, matched on (focusNode, sourceShape). |
| `fixture-concept-kinds-data.ttl` | **RDF 1.2** (annotation syntax; rdflib cannot parse it). A junction splitting a flow, a location composing that junction, a relationship (its reifier) aggregated by a grouping and associated with an element, and one probe typed as both an element and a relationship. Every relationship is reified with an identifier, so only the probe is reported. Data graph only. |
| `fixture-concept-kinds-expected.ttl` | oracle: the only node that may be both an element and a relationship or relationship connector after RDFS entailment, and the exact `avcore:ConceptKindsDisjoint` violation, matched on (focusNode, sourceShape). Run with Apache Jena 6 — see below. |
| `fixture-junctions-data.ttl` | **RDF 1.2.** One case per Chapter 5 / Table 21 rule for junctions and for relationships as endpoints (see the file header). Data graph only. |
| `fixture-junctions-expected.ttl` | oracle: the exact named-shape results, matched on (focusNode, sourceShape). |
| `../../tools/profile_conformance.py` | runner: executes all four oracles below, exit 1 on any mismatch. Requires `pyshacl`. |

The fixture TBox is deliberately independent of the `myModel:` examples — those are documented as
free-to-change samples, and a conformance oracle must not break when documentation evolves. **Do not
edit the fixture files without regenerating the expected files beside them.**

## The four oracles

```
python3 tools/profile_conformance.py
```

1. **Rule oracle** — running `fix:BetaKindRule` must produce exactly the triples in
   `fixture-profile-materialized.ttl`. Guards the rule and the repository's execution model
   (standalone self-selecting SPARQL rules); an extra triple means the rule fires outside its scope
   (`fix:probe-alpha-only` is the scoping probe).
2. **Instance oracle** — after rules, validation must report exactly the violations in
   `fixture-profile-expected.ttl`. Each probe guards one mechanism:

   | probe | must | guards |
   |---|---|---|
   | `fix:probe-conforming` | conform | rule-before-validation ordering (skipped rules surface as an extra `sh:hasValue` violation here) |
   | `fix:probe-deviant` | fail `sh:hasValue` | fixed-value immutability — the instance cannot override the profile-pinned value |
   | `fix:probe-excess` | fail `sh:maxCount` | the cardinality cap — pinned value plus extras is not conformance |
   | `fix:probe-missing-inherited` | fail `sh:minCount` on `alphaCode` (declared on `fix:Alpha`, node typed only `fix:Beta`) | attribute inheritance via subclass targeting — the canary for silent under-validation |
   | `fix:probe-alpha-only` | conform, untouched by the rule | rule scoping |

3. **Meta oracle** — validating `fixture-pattern-bad.ttl` against
   `validation/archimate_validation_profile_pattern.ttl` must report exactly the violations in
   `fixture-pattern-expected.ttl`, one per malformed class (marker/subclass mismatch,
   self-specialization, missing `owl:Class`, nested class not naming its ArchiMate primitive,
   uncapped fixed attribute, fixed value outside its datatype, fixed value contradicting an
   ancestor's, two `archimate:profileOrder` values, an `archimate:profileAspect` pointer at a
   class with no marker).
   Note the last one is reported with the named property shape `avpat:ProfileOrderValue` as
   `sh:sourceShape`, since SHACL core results cite the property shape, not the node shape. `fixbad:FixedParent` is well-formed by
   construction — a violation on it means a meta-shape broadened.
4. **Examples check** — the shipped example profiles (`ontology/archimate_profile_examples.ttl` +
   `validation/archimate_validation_profile_examples.ttl`) must conform to the meta-shapes.

## Reading a failure

| outcome | meaning |
|---|---|
| violation expected **and** reported | mechanism confirmed |
| expected, **not** reported | a shape went inert: subclass axioms missing from the data graph, implicit class targets not firing on this engine, or a constraint narrowed |
| reported, **not** expected | a constraint broadened, the rule harness was skipped, or a rule fired outside its scope |

## The concept-kinds oracles

The fixture is RDF 1.2, so it runs on Apache Jena 6 (`riot`, `infer`, `sparql`, `shacl` in the
distribution's `bin/`), not rdflib. From the repository root:

```
grep -v 'owl:imports' validation/archimate_validation_core.ttl > /tmp/core-shapes.ttl
cat ontology/archimate.ttl validation/conformance/fixture-concept-kinds-data.ttl > /tmp/kinds.ttl
infer --rdfs=ontology/archimate.ttl /tmp/kinds.ttl > /tmp/kinds-entailed.nt

# 1. entailment oracle — expect exactly fixk:probe-both
sparql --data=/tmp/kinds-entailed.nt --results=csv "PREFIX archimate: <https://purl.org/archimate#>
  SELECT DISTINCT ?x WHERE { ?x a archimate:Element . { ?x a archimate:Relationship } UNION { ?x a archimate:RelationshipConnector } }"

# 2. validation oracle — expect exactly (fixk:probe-both, avcore:ConceptKindsDisjoint)
shacl validate --shapes=/tmp/core-shapes.ttl --data=/tmp/kinds-entailed.nt > /tmp/kinds-report.ttl
sparql --data=/tmp/kinds-report.ttl --results=csv "PREFIX sh: <http://www.w3.org/ns/shacl#>
  SELECT ?focus ?shape WHERE { ?r a sh:ValidationResult ; sh:focusNode ?focus ; sh:sourceShape ?shape }"
```

The `owl:imports` line is stripped because Jena's `shacl` dereferences it and the PURL serves
`text/plain`; the ontology is concatenated into the data instead.

Appendix B.6 lets a relationship start or end at a relationship or a junction, and lets grouping and
location aggregate or compose any concept. Relationship properties therefore have domain and range
`archimate:Concept`. Under RDFS entailment, a domain or range of `archimate:Element` on any
relationship property *or on one of its super-properties* types every such junction and relationship
as an element, silently. The two oracles pin that this does not happen:

1. **Entailment oracle** — after RDFS entailment, the nodes that are both an element and a relationship
   or relationship connector are exactly `fixk:probe-both`, the one typed that way on purpose.
   `fixk:j1` (junction) and `fixk:rel1` (relationship) appearing here means a domain or range has
   narrowed to Element again.
2. **Validation oracle** — `avcore:ConceptKindsDisjoint` reports exactly `fixk:probe-both`.

## The junction oracle

Same toolchain as the concept-kinds oracles. From the repository root:

```
cat validation/archimate_validation_core.ttl validation/archimate_validation_metamodel.ttl \
    validation/archimate_validation_relationships.ttl | grep -v 'owl:imports' > /tmp/shapes.ttl
cat ontology/archimate.ttl derivation/archimate_derivation_axioms.ttl \
    validation/conformance/fixture-junctions-data.ttl > /tmp/junctions.ttl
infer --rdfs=ontology/archimate.ttl /tmp/junctions.ttl > /tmp/junctions.nt
shacl validate --shapes=/tmp/shapes.ttl --data=/tmp/junctions.nt > /tmp/junctions-report.ttl
sparql --data=/tmp/junctions-report.ttl --results=csv "PREFIX sh: <http://www.w3.org/ns/shacl#>
  SELECT ?focus ?shape WHERE { ?r a sh:ValidationResult ; sh:focusNode ?focus ; sh:sourceShape ?shape
  FILTER isIRI(?shape) }"
```

Expect exactly the eight rows in `fixture-junctions-expected.ttl`. A missing row means a junction or
relationship-endpoint rule went inert; an extra row on `fixj:jOK`, `fixj:jTrig`, `fixj:jAcc`, `fixj:grp`
`fixj:f1` or `fixj:jDangle` means a false violation has come back.
