# Derivation

ArchiMate 3.2 Appendix B derivation as portable RDF: the normative relationship tables, a generator,
and SPARQL rules that consume what it produces. Everything needed to use this is in this repository.

## Files

| path | role |
|---|---|
| `relationships.xml` | the Appendix B tables, **case-significant**: `UPPERCASE` = direct, `lowercase` = derived. Source of truth. |
| `../tools/relationships2axioms.py` | generator; reads the tables, writes everything marked generated below. |
| `archimate_derivation_axioms.ttl` | *generated.* **Load this.** Relationship letters, categories, and the permitted matrix in both forms. |
| `archimate_derivation_strengths.ttl` | the B.2.2 / B.3.3 strength orderings as integers. Load this — the weakest-link rules compare them. |
| `archimate_derivation_provenance.ttl` | terms recording where a derived relationship came from. Load this — every rule writes them. |
| `archimate_derivation_rules.ttl` | DR1–DR8 and PDR1–PDR12 as SPARQL 1.2 CONSTRUCT rules writing RDF 1.2 reifiers. |
| `archimate_derivation_gate.ru` | SPARQL 1.2 Update: the validation gate between rule output and the model (below). |
| `conformance/fixture-direct.ttl` | *generated.* The direct relationships as type-level instance data. **Test data — never load into a working repository.** |
| `conformance/fixture-derived.ttl` | *generated.* The derived relationships, same shape. Test data. |

Regenerate with:

```
python3 tools/relationships2axioms.py derivation/relationships.xml derivation/conformance
```

## Load order

1. `ontology/archimate.ttl`
2. `derivation/archimate_derivation_axioms.ttl` — **required.** Supplies the categories and the
   permitted matrix the rules match against.
3. `derivation/archimate_derivation_strengths.ttl` — **required.** Without it the weakest-link
   premises never bind and DR2/PDR7 derive nothing, with no error.
4. `derivation/archimate_derivation_provenance.ttl` — declares the provenance terms every rule writes.
5. `derivation/archimate_derivation_rules.ttl`
6. your model data

## Permitted, and permitted *directly*

The tables distinguish two things a flat matrix cannot, and both are generated:

| predicate | meaning |
|---|---|
| `archi:permits<Relation>` | permitted, whether directly or by derivation — 10,610 triples |
| `archi:permitsDirect<Relation>` | permitted **directly**: assertable per the metamodel — 5,822 triples |

Every `permitsDirect` triple is also a `permits` triple. A pair that is permitted but *not*
permitted-direct is one Appendix B sanctions only as the conclusion of a derivation, so the two
predicates answer different questions:

```sparql
# May a modeller draw this?
ASK { archi:ApplicationComponent archi:permitsDirectRealization archi:ApplicationProcess }

# May it exist at all, including as a derived relationship?
ASK { archi:ApplicationComponent archi:permitsRealization archi:ApplicationProcess }
```

`archi:permittedBy` maps a relation to the predicate carrying its permissions, so one generic query can
look up permission for whatever relation it is handling. `archi:permittedDirectlyBy` does the same for the direct
half; `validation/archimate_validation_relationships.ttl` uses it to hold every drawn relationship to
`permitsDirect`.

## Valid and potential derivations

Appendix B separates the two and so do the rules. **DR1–DR8** are valid: the specification permits
asserting what they produce. **PDR1–PDR12** are potential — B.3 says a potential derivation "might be
relevant but may also be wrong… it is up to the modeler to decide". Asserting a PDR result without a
modeller's judgement asserts something the specification does not sanction.

The rules respect that difference in what they write. A valid rule **asserts** the derived triple and
reifies it; a potential rule only **reifies** it, so the suggestion is recorded without entering the
model. A modeller accepts a suggestion by asserting the triple its reifier reifies. Unasserted
suggestions also never chain into further derivations.

`archimate:confidence` records which a given derived relationship was:
`archimate:ValidDerivation` or `archimate:PotentialDerivation`.

## What a rule records about what it derived

The rules are SPARQL 1.2 and need an RDF 1.2 engine (Apache Jena 6). Every derived relationship is a
named **RDF 1.2 reifier** of its triple, typed `archimate:Relationship` with an `archimate:identifier`
like any drawn relationship, and carries four provenance terms, so a derivation can be explained and
undone without re-running anything:

| term | value |
|---|---|
| `archimate:confidence` | `archimate:ValidDerivation` or `archimate:PotentialDerivation` |
| `archimate:derivationRule` | the rule's own IRI, e.g. `deriv:DR2_StructuralChain` |
| `archimate:derivedFrom` | the **reifiers of the premise relationships** the rule matched — one per premise |
| `archimate:description` | a human-readable note |

The first three are IRIs rather than strings, which is what makes them useful. `derivationRule` can
be matched exactly instead of by substring — `"PDR1"` is a prefix of `PDR10`, `PDR11` and `PDR12` —
and it joins to the rule's own label and comment. `derivedFrom` names the specific relationships the
derivation consumed, by their own IRIs, so a modeller reviewing a suggestion can be shown exactly why
it was proposed — even where two relationships share one triple:

```sparql
# Which relationships justified this derived relationship?
SELECT ?premise ?ss ?pp ?oo WHERE {
  ?derived rdf:reifies <<( ?s ?p ?o )>> ;
           archimate:derivedFrom ?premise .
  ?premise rdf:reifies <<( ?ss ?pp ?oo )>> .
}
```

Reifier IRIs are deterministic, `urn:archimate:derived:<sha1>` over the conclusion, the rule and the
premises, with identifier `derived_<sha1>`. Re-running a rule writes nothing new, and two chains that
reach the same conclusion are two reifiers of one triple, each with its own `derivedFrom`.

**Scope.** The rules are whole-graph: run to a fixpoint over a large model, chained derivations grow
quadratically. Run them over a bounded subgraph, or search from a given source to a given target.

## The validation gate

The Appendix B tables inside each rule only say a derived relationship *type* is permitted between two
endpoint *types*. They do not check what validation checks — no circular composition, composition part
uniqueness, identifiers. So rule output goes to a staging graph, not the model, and
`archimate_derivation_gate.ru` lets a candidate in only if adding it introduced no new violation:

1. Run the rules over the model plus `<urn:archimate:derivation:staging>`, inserting their results
   into staging (repeat the valid rules until nothing new is added).
2. Validate the model alone → `<urn:archimate:derivation:report:baseline>`.
3. Validate the model plus staging → `<urn:archimate:derivation:report:staged>`.
4. Run the gate. A violation in the staged report with no match in the baseline rejects every candidate
   whose subject, object or reifier is its focus node; rejection cascades along `derivedFrom`;
   surviving valid candidates are asserted, surviving potential ones promoted as reifiers only.
5. Drop the staging and report graphs.

Level 2 (`validation/archimate_validation_metamodel.ttl`) is the **direct** metamodel — what a modeller
may draw — so it judges only drawn relationships. A relationship Appendix B permits only as a derivation
(lowercase in `relationships.xml`) would otherwise be rejected for not being drawable. Derived
relationships face core (Level 1) and the Appendix B matrix (Level 3).

Measured on the conformance fixture (Jena 6.2, TDB2): 32,905 valid and 1,049 potential candidates,
validation of model plus staging 294 s, gate 44 s; deliberately faulty candidates and everything derived
from them rejected, nothing else.

## Restrictions as positive premises

Several of the specification's rules read "R holds *unless* X". The cased tables let that be expressed
without negation, because they state **positively** which `(sourceType, relation, targetType)` triples
are permitted — so requiring the permission is enough:

```sparql
?a ?rel ?b .
?a a ?sourceType . ?b a ?targetType .
?rel archi:permittedBy ?p .
?sourceType ?p ?targetType .      # the restriction, as a lookup
```

## Using the fixtures as a conformance oracle

Load `archimate_derivation_axioms.ttl` plus `conformance/fixture-direct.ttl`, run the rules, and diff
the inferred relationships against `conformance/fixture-derived.ttl`. "Inferred" means the asserted
triples the valid rules add **plus** the triples the potential rules only reify
(`?r rdf:reifies <<( ?s ?p ?o )>>` with `archimate:confidence archimate:PotentialDerivation`), since
potential derivations are no longer asserted:

| outcome | meaning |
|---|---|
| inferred **and** in `fixture-derived` | rule confirmed against the specification |
| in `fixture-derived`, **not** inferred | missing or incorrect rule |
| inferred, **permitted nowhere** | a restriction the rules fail to enforce |

Counts from the current tables: 61 concepts, 10,610 permitted triples, of which 5,822 are direct and
4,788 derived. A private downstream fork with its own consuming application keeps the same derived
half (also 4,788) but a larger direct half — the two only disagree there, and only because of
`Junction` (below).

## Junction is a connector, not a concept pair

`Junction` merges or splits relationships of one type per diagram, not per concept pair, so it has no
natural row in a matrix built to answer "which relationships are permitted between two *concept*
types" — a private downstream fork with its own consuming application carries 61 rows for it anyway
(all `ACFGINORSTV`), because its application has to let people draw a junction with any relationship
type; this table, being a specification rendering rather than a drawing surface, leaves it out. A
relationship "through" a junction is really two relationships meeting at a shared node
(`A --rel--> Junction --rel--> B`), and something has to say which relationship types may reach that
node at all: `deriv:JunctionTransparency` (`archimate_derivation_rules.ttl`) derives the direct
`A --rel--> B` once the endpoint types permit it; `<#JunctionRelationshipHomogeneity>`
(`validation/archimate_validation_metamodel.ttl`) enforces that both hops share one relationship type
— structural in the rule itself, so the shape isn't a dependency of it, it catches a different failure
the rule can't: a modeller *asserting* mismatched types through a junction.
