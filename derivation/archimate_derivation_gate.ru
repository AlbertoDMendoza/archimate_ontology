# Derivation validation gate — SPARQL 1.2 Update
#
# The Appendix B tables inside each rule only say a derived relationship TYPE is permitted between two
# endpoint TYPES. They do not check what validation checks: no circular composition, composition part
# uniqueness, the Level 2 metamodel patterns, the Level 3 matrix shapes. This gate keeps a derived
# relationship out of the model until the model with it still validates as well as it did without it.
#
# GRAPHS
#   default graph                              the model (what is validated, and what the gate writes to)
#   <urn:archimate:derivation:staging>         rule output: candidate reifiers, and the triples the
#                                              valid rules assert
#   <urn:archimate:derivation:report:baseline> SHACL report for the model alone
#   <urn:archimate:derivation:report:staged>   SHACL report for the model plus staging
#
# PROCEDURE (the application drives steps 1-3; this file is steps 4-6)
#   1. Run the rules over the model plus staging, INSERTing each rule's CONSTRUCT result into staging.
#      Repeat the valid rules until nothing new is added, so chains of derivations stay in staging.
#   2. Validate the model alone; load the report into report:baseline.
#   3. Validate the model plus staging (one data graph, the union); load the report into report:staged.
#   4-6. Run this file: it marks rejected candidates, cascades the rejection, and promotes the rest.
#   Then drop the staging and report graphs (last operation, commented out so a run can be inspected).
#
# REJECTION. SHACL reports a focus node (and a path and value where the shape gives them), never "this
# triple", so a violation is attributed to every candidate whose subject, object or reifier is the
# focus node of a NEW violation -- one in report:staged with no match in report:baseline. That is
# conservative: a sound candidate touching the same element is rejected with the faulty one, and
# nothing that introduced a violation gets through. A violation is matched across the two reports on
# focus node, constraint component, path, value and, where it is an IRI, source shape. (Property shapes
# are blank nodes, which differ between reports, so they are matched on the rest.)
#
# VALID candidates that survive are asserted, reifier and all. POTENTIAL candidates that survive are
# promoted as reifiers only: they stay suggestions until a modeller asserts their triple.

PREFIX rdf:       <http://www.w3.org/1999/02/22-rdf-syntax-ns#>
PREFIX sh:        <http://www.w3.org/ns/shacl#>
PREFIX archimate: <https://purl.org/archimate#>

# 4. Reject every candidate that a NEW violation's focus node touches.
# Driven from the report, not from staging: first the (few) new violations, then for each one the
# candidates it touches. Joining every candidate to every result first is a cross product that runs
# for hours on a large staging graph.
INSERT { GRAPH <urn:archimate:derivation:staging> { ?d archimate:rejectedBy ?res } }
WHERE {
    {
        SELECT ?res ?f WHERE {
            GRAPH <urn:archimate:derivation:report:staged> {
                ?res rdf:type sh:ValidationResult ;
                     sh:focusNode ?f ;
                     sh:sourceConstraintComponent ?comp ;
                     sh:sourceShape ?shape .
                OPTIONAL { ?res sh:resultPath ?path }
                OPTIONAL { ?res sh:value ?val }
            }
            FILTER NOT EXISTS {
                GRAPH <urn:archimate:derivation:report:baseline> {
                    ?b rdf:type sh:ValidationResult ;
                       sh:focusNode ?f ;
                       sh:sourceConstraintComponent ?comp ;
                       sh:sourceShape ?bshape .
                    OPTIONAL { ?b sh:resultPath ?bpath }
                    OPTIONAL { ?b sh:value ?bval }
                    FILTER (isBlank(?shape) || sameTerm(?shape, ?bshape))
                    FILTER (sameTerm(COALESCE(?bpath, sh:none), COALESCE(?path, sh:none)))
                    FILTER (sameTerm(COALESCE(?bval, sh:none), COALESCE(?val, sh:none)))
                }
            }
        }
    }
    GRAPH <urn:archimate:derivation:staging> {
        { ?d rdf:reifies <<( ?f ?p1 ?o1 )>> }          # the focus is the candidate's subject
        UNION { ?d rdf:reifies <<( ?s2 ?p2 ?f )>> }    # ... its object
        UNION { ?f rdf:reifies ?t3 . BIND(?f AS ?d) }  # ... or the candidate's reifier itself
    }
} ;

# 5. Cascade: a candidate derived, at any depth, from a rejected candidate has lost its justification.
INSERT { GRAPH <urn:archimate:derivation:staging> { ?d archimate:rejectedBy ?res } }
WHERE {
    GRAPH <urn:archimate:derivation:staging> {
        ?d archimate:derivedFrom+ ?premise .
        ?premise archimate:rejectedBy ?res .
    }
} ;

# 6a. Promote surviving VALID candidates: assert the triple and copy the reifier.
INSERT { ?s ?p ?o . ?d ?dp ?dv }
WHERE {
    GRAPH <urn:archimate:derivation:staging> {
        ?d archimate:confidence archimate:ValidDerivation ;
           rdf:reifies ?t ;
           ?dp ?dv .
    }
    FILTER NOT EXISTS { GRAPH <urn:archimate:derivation:staging> { ?d archimate:rejectedBy ?any } }
    BIND(SUBJECT(?t) AS ?s)
    BIND(PREDICATE(?t) AS ?p)
    BIND(OBJECT(?t) AS ?o)
} ;

# 6b. Promote surviving POTENTIAL candidates as reifiers only (the triple stays unasserted).
INSERT { ?d ?dp ?dv }
WHERE {
    GRAPH <urn:archimate:derivation:staging> {
        ?d archimate:confidence archimate:PotentialDerivation ;
           ?dp ?dv .
    }
    FILTER NOT EXISTS { GRAPH <urn:archimate:derivation:staging> { ?d archimate:rejectedBy ?any } }
}

# 7. Clean up once the result has been inspected:
# ; DROP SILENT GRAPH <urn:archimate:derivation:staging>
# ; DROP SILENT GRAPH <urn:archimate:derivation:report:baseline>
# ; DROP SILENT GRAPH <urn:archimate:derivation:report:staged>
