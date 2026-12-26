local declaration = {};

--- Evaluate a declaration after name resolution is implemented.
--- @param decl node.decl
--- @param scope table
function declaration.evaluate(decl, scope)
	error("declaration evaluation is not implemented", 2);
end

return declaration;