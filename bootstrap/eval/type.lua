local type_eval = {};

--- Evaluate a type expression after name resolution is implemented.
--- @param type_node node.exp
--- @param scope table
function type_eval.evaluate(type_node, scope)
	error("type evaluation is not implemented", 2);
end

return type_eval;
