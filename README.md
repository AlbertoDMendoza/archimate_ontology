# Archimate Ontology (OWL + SHACL)
An OWL/RDF 1.2 formalization of the ArchiMate® 3.2 Specification, including executable validation using SHACL.

This repository provides:
* OWL ontology of ArchiMate enterprise architecture language
* SKOS file with ArchiMate vocabulary, published as HTML
* SHACL constraints that enforce the ArchiMate metamodel
* Support for custom profiles and specializations
* Appendix B derivation rules, and the relationship matrix as queryable RDF —
  distinguishing what may be asserted directly from what only a derivation may produce
* Relationships as RDF 1.2 reifiers, each with its own identity and attributes
* ArchiMate 4 compatibility classes, so queries written for ArchiMate 4 run on 3.2 models

The goal of this project is to provide a semantically rigorous, standards-faithful representation of ArchiMate suitable for:
* Enterprise architecture modeling on RDF graphs
* Semantic querying and reasoning
* Automated model validation and conformance checking
* Knowledge graph integration with enterprise systems
* Tool-independent architecture repositories
* Advanced impact and dependency analysis
* Architecture governance automation
* Ontology alignment and research
* Controlled language extensions and profiling
* Foundations for enterprise digital twins and AI-assisted architecture

This repository models the language itself, not a specific tool implementation.

### Namespace - Permanent URL
  https://purl.org/archimate#
  
### Last Updated Date
  2026-12-29
  
### Author
  Alberto D. Mendoza  
  https://albertodmendoza.net

## Releases
| Release | RDF | Relationship table | Where |
|---|---|---|---|
| **v3** (current) | **RDF 1.2** — relationships are reifiers | Appendix B case-significant: direct vs. derived, checked cell by cell against the B.5 tables | tag `v3`, `main` |
| **v2** | RDF-star — relationship metadata on quoted triples | case-significant, direct vs. derived | tag `v2-beta`, branch `v2-beta-maintenance` |
| **v1** | RDF-star | flat: every permitted relationship treated alike | tag `v1-beta`, branch `v1-beta-maintenance` |

Each module carries an `owl:versionIRI` named after the release tag, e.g.
`https://purl.org/archimate/owl/v3`, and v3 modules that existed in v2 declare
`owl:priorVersion` and `owl:incompatibleWith` the v2-beta IRI: data written as RDF-star for v2 does
not validate against v3. Term IRIs (`https://purl.org/archimate#…`) do not change between releases.

Use v2 on a store that supports RDF-star but not RDF 1.2.

## RDF 1.2
ArchiMate relationships have identity: an identifier, a name, attributes such as an access type, and they
can themselves be the end of another relationship (a grouping aggregating a relationship, an association
to a relationship). A relationship's **type** is an OWL object property, and each
relationship in a model is a **named RDF 1.2 reifier** of the triple it connects:

```turtle
:actor archimate:assignment :process ~ :rel_1 {|
    a archimate:Relationship ;
    archimate:identifier "rel_1" ;
    archimate:name "Handles orders" |} .
```

The annotation syntax asserts the triple and names its reifier in one statement. The reifier is what a
model, a grouping or another relationship refers to, and two relationships of the same type between the
same two elements are two reifiers of one triple. The design note in `ontology/archimate.ttl` has the
full rules.

* **Relationships** — each is a reifier typed `archimate:Relationship`; its attributes (`accessType`,
  `influenceModifier`, `isDirected`) sit on the reifier.
* **Validation** — every relationship is an identified reifier of exactly one asserted relationship
  triple; Level 2 (the metamodel figures) judges drawn relationships; Level 3 holds a drawn relationship
  to the *direct* half of Appendix B; junctions and relationships-as-endpoints follow Chapter 5 and
  Table 21, including whether a path through a junction is permitted end to end.
* **Relationship table** — `derivation/relationships.xml` matches the Appendix B.5 tables cell by cell:
  5,209 direct and 5,401 derived of 10,610 permitted relationships.
* **Derivation** — each derived relationship is a reifier recording its confidence, rule and the
  relationships it was derived from; valid derivations are asserted, potential ones only recorded, since
  Appendix B.3 leaves them to the modeler.
* **Profiles** — relationship types can be profiled as well as elements.

**Requirements.** The files use RDF 1.2 Turtle and SPARQL 1.2 (triple terms, reifiers, annotation syntax),
so they need an RDF 1.2 engine such as Apache Jena 6. RDF-star-only stores and parsers (RDF4J 4.x,
GraphDB 10.x, rdflib 7.x) reject them.

## ArchiMate 4 Compatibility
ArchiMate 4 turns the generic concepts of the 3.2 metamodel into its concrete elements and drops their
layer variants. `ontology/archimate.ttl` declares them as abstract classes above the 3.2 layer elements,
under the names ArchiMate 4 uses — `archimate:Process`, `Function`, `Interaction`, `Event`,
`Collaboration`, `Service`, `Interface` and `Role` — so a query written for ArchiMate 4,

```sparql
SELECT ?p WHERE { ?p rdf:type/rdfs:subClassOf* archimate:Process }
```

returns every process in a 3.2 model, profile instances included. The classes have no Appendix B row
and change no validation result. The SKOS vocabulary groups them as *ArchiMate 4 Elements*.

Two of them are not concrete elements in ArchiMate 4. `Interface` stays abstract there, and the business,
application and technology interfaces remain the concrete elements. `Interaction` has no ArchiMate 4
counterpart.

## SKOS Vocabulary
`ontology/archimate_skos.ttl` names every concept in English and Spanish. A concept that is also an
OWL term, such as every element, uses that term's own IRI (`archimate:BusinessActor`). SKOS has no
order among siblings, so each concept carries `archimate-skos:order`, an integer giving its place among
the concepts that share its `skos:broader` parent, in the order the specification presents them:

```sparql
SELECT ?c WHERE { ?c skos:broader archimate:Layer ; archimate-skos:order ?n } ORDER BY ?n
```

The collections are ordered (`skos:OrderedCollection`). Each follows a stated rule, and the
collections for an aspect hold exactly the elements the OWL ontology classes under it:
*Active Structure Elements*, *Behavior Elements* and *Passive Structure Elements*. Grouping,
Location, Product and Plateau are composite elements, belong to no aspect, and are in none of the
three.

## Repo Structure
<pre>
ontology/
├── archimate.ttl                        # Main ontology file (purl.org/archimate/owl)
├── archimate_skos.ttl                   # Vocabulary (purl.org/archimate/skos)
├── archimate_profile.ttl                # archimate:profileSpecialization (class-level profile marker)
└── archimate_profile_examples.ttl       # Profile examples, elements and relationships

validation/
├── archimate_validation_core.ttl              # Level 1: graph integrity, concept and relationship-reifier requirements
├── archimate_validation_metamodel.ttl         # Level 2: metamodel pattern rules (drawn relationships), junctions, attributes
├── archimate_validation_relationships.ttl     # Level 3: Appendix B matrix, direct relationships, junction paths
├── archimate_validation_profile_pattern.ttl   # Meta-shapes that validate profile definitions
├── archimate_validation_profile_examples.ttl  # Profile-specific SHACL shapes (example)
└── conformance/                               # Test fixtures with expected results — see conformance/README.md

derivation/                              # see derivation/README.md
├── relationships.xml                    # Appendix B Relationships matrix, CASE-SIGNIFICANT: UPPERCASE = direct, lowercase = derived. Source of truth.
├── archimate_derivation_axioms.ttl      # generated: categories, strength orderings, permits / permitsDirect matrices
├── archimate_derivation_rules.ttl       # DR1–DR8 and PDR1–PDR12 as SPARQL 1.2 CONSTRUCT rules
├── archimate_derivation_provenance.ttl  # terms recording where a derived relationship came from
└── conformance/                         # generated test fixtures — never load into a working repository

tools/
├── relationships2axioms.py           # generates the axioms and fixtures from relationships.xml
└── profile_conformance.py            # runs the profile conformance oracles

archimate.html                        # Human-readable vocabulary, English / Spanish (purl.org/archimate#), generated from archimate_skos.ttl
</pre>

## Specification 
This Ontology is a rendition of The Open Group® ArchiMate® 3.2 Specification. See the full specification at https://pubs.opengroup.org/architecture/archimate3-doc/. The model tries to remain faithful to the ArchiMate® 3.2 specification. No semantic reinterpretation is introduced at the base ontology level.

## License
© Alberto D. Mendoza | Licensed under Apache 2.0 | 
ArchiMate® is a registered trademark of The Open Group.
This ontology is an independent formalization and is not an official Open Group publication.

 
