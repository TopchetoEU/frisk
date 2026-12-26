--- @class chunk.exp.var
--- @field kind "var"
--- @field name string

--- @class chunk.exp.const
--- @field kind "const"
--- @field val any

--- @class chunk.exp.call
--- @field kind "call"
--- @field func chunk.exp
--- @field args chunk.exp[]

--- @class chunk.exp.assign
--- @field kind "assign"
--- @field dst string
--- @field val chunk.exp

--- @alias chunk.exp
--- | chunk.exp.var
--- | chunk.exp.const
--- | chunk.exp.call
--- | chunk.exp.assign

--- @class chunk.src.var
--- @field kind "var" | "arg"
--- @field idx integer

--- @class chunk.src.decl
--- @field kind "decl"
--- @field name string

--- @class chunk.src.string
--- @field kind "string"
--- @field data integer[]

--- @class chunk.src.int
--- @field kind "int" | "char"
--- @field data integer

--- @class chunk.src.float
--- @field kind "float"
--- @field data number

--- @class chunk.src.tuple.member
--- @field name? string | chunk.src
--- @field val chunk.src

--- @class chunk.src.tuple
--- @field kind "tuple"
--- @field members chunk.src.tuple.member[]
--- @field spreads chunk.src[]

--- @class chunk.src.member
--- @field kind "member"
--- @field src chunk.src
--- @field name string

--- @alias chunk.src
--- | chunk.src.var
--- | chunk.src.decl
--- | chunk.src.string
--- | chunk.src.int
--- | chunk.src.float
--- | chunk.src.tuple
--- | chunk.src.member

--- @class chunk.dst.var
--- @field kind "var"
--- @field idx integer
--- @field lifetime integer If -1, assumed to be assigned later

--- @class chunk.dst.return
--- @field kind "return"
--- @field val chunk.src
--- @field refs table<integer, chunk.src> For each ref var maps a "return" value, effectively assigned post-call

--- @class chunk.dst.cond
--- Jumps only if the
--- @field kind "cond"
--- @field val chunk.src
--- @field refs table<integer, chunk.src> For each ref var maps a "return" value, effectively assigned post-call

--- @class chunk.node
--- @
--- @field val chunk.exp
--- @field lifetime integer With this note and onwards, the lifetime of the node ends. Doesn't follow the structure of the
--- @field cond_next? integer If not nil and
--- @field next integer

local walkers = {};

local function location(loc)
	if not loc then return "<unknown location>" end
	return loc.filename .. ":" .. loc.row .. ":" .. loc.col;
end

local function lookup(ctx, name)
	local curr = ctx;
	local depth = 0;
	while curr do
		local symbol = curr.symbols[name] or curr.types[name];
		if symbol then return symbol, depth end
		curr = curr.parent;
		depth = depth + 1;
	end
	return nil;
end

local function declare(ctx, part, decl, is_export)
	local name = table.concat(part.name, ".");
	local target = ctx;
	if part.name[1] == "outer" and #part.name > 1 then
		target = ctx.parent;
		if not target then error(decl, "'outer' has no enclosing namespace") end
		name = table.concat(part.name, ".", 2);
	end

	local is_type = part.val and (part.val.kind == "struct" or part.val.kind == "union") or false;
	local namespace = is_type and target.types or target.symbols;
	local symbol = namespace[name];
	if not part.add or not symbol then
		symbol = { name = name, declarations = {} };
		namespace[name] = symbol;
	end

	local declaration = {
		name = name,
		part = part,
		node = decl,
		export = is_export or false,
		is_type = is_type,
	};
	table.insert(symbol.declarations, declaration);
	part.binding = declaration;
	return declaration;
end

local function bind_name(ctx, var)
	local symbol, depth = lookup(ctx, var.name);
	if not symbol then error(var, "unresolved name '" .. var.name .. "'") end

	var.binding = symbol;
	local declaration = symbol.declarations[#symbol.declarations];
	print("binding: " .. location(var.loc) .. " " .. var.name .. " -> " .. location(declaration.node.loc) .. " " .. symbol.name .. " (scope depth " .. depth .. ")");
end

local walk;
local resolve_chunk;

--- Resolve a queued child immediately instead of at its parent's chunk end.
--- @param ctx resolver.context
--- @param child resolver.child
force_resolve_child = function(ctx, child)
	if child.resolved or child.resolving then return end
	child.resolving = true;
	if child.before then child.before(child.context) end
	resolve_chunk(child.context, child.body);
	child.resolving = false;
	child.resolved = true;
end

--- Queue a lexical subchunk. It is walked after the current chunk by default.
--- @param ctx resolver.context
--- @param body node.stm[]
--- @param before? fun(child: resolver.context)
--- @return resolver.child
local function add_child(ctx, body, before)
	local child_ctx = new_context(ctx);
	local child = { context = child_ctx, body = body, before = before, resolved = false, resolving = false };
	table.insert(ctx.children, child);
	return child;
end

walkers.var = function(ctx, value)
	bind_name(ctx, value);
end

walkers.lit_str = function() end
walkers.lit_int = function() end
walkers.lit_fl = function() end
walkers["break"] = function() end
walkers["continue"] = function() end

walkers.tuple_member = function(ctx, value)
	if type(value.key) == "table" then walk(ctx, value.key) end
	walk(ctx, value.val);
end

walkers.tuple_spread = function(ctx, value)
	walk(ctx, value.val);
end

walkers.tuple = function(ctx, value)
	for _, member in ipairs(value.members) do walk(ctx, member) end
end

walkers.call = function(ctx, value)
	walk(ctx, value.func);
	walk(ctx, value.args);
end
walkers.index = walkers.call

walkers.member = function(ctx, value)
	walk(ctx, value.obj);
	if type(value.key) == "table" then walk(ctx, value.key) end
end

walkers.op = function(ctx, value)
	for _, arg in ipairs(value.args) do walk(ctx, arg) end
end

walkers.assign = function(ctx, value)
	walk(ctx, value.target);
	walk(ctx, value.val);
end

walkers.struct = function(ctx, value)
	for _, field in ipairs(value.fields) do walk(ctx, field.type) end
end
walkers.union = walkers.struct

walkers.signature = function(ctx, value)
	for _, param in ipairs(value.params) do walk(ctx, param.type) end
	if value.spread then walk(ctx, value.spread.type) end
	walk(ctx, value.ret);
end

walkers.func = function(ctx, value)
	local body = value.body.kind == "block" and value.body.body or { value.body };
	add_child(ctx, body, function(child_ctx)
		for _, param in ipairs(value.sig.params) do
			if param.name then
				local part = { name = { param.name }, add = false };
				local declaration = { kind = "parameter", loc = value.loc };
				declare(child_ctx, part, declaration, false);
			end
		end
		if value.sig.spread and value.sig.spread.name then
			local part = { name = { value.sig.spread.name }, add = false };
			local declaration = { kind = "parameter", loc = value.loc };
			declare(child_ctx, part, declaration, false);
		end
		walk(child_ctx, value.sig);
	end);
end

walkers.decl = function(ctx, value, is_export)
	for _, part in ipairs(value.parts) do declare(ctx, part, value, is_export) end
	for _, attrib in ipairs(value.attribs) do walk(ctx, attrib) end
	if value.type then walk(ctx, value.type) end
	for _, part in ipairs(value.parts) do
		if part.val then walk(ctx, part.val) end
	end
end

walkers.export = function(ctx, value)
	walkers.decl(ctx, value.decl, true);
end

walkers.export_alias = function(ctx, value)
	walk(ctx, value.val);
end

walkers.block = function(ctx, value)
	add_child(ctx, value.body);
end

local function queue_statement(ctx, statement)
	if statement.kind == "block" then
		return add_child(ctx, statement.body);
	end
	return add_child(ctx, { statement });
end

walkers.cond = function(ctx, value)
	walk(ctx, value.cond);
	queue_statement(ctx, value.if_body);
	if value.else_body then queue_statement(ctx, value.else_body) end
end

walkers.loop = function(ctx, value)
	if value.cond then walk(ctx, value.cond) end
	if value.pre_body then queue_statement(ctx, value.pre_body) end
	if value.post_body then queue_statement(ctx, value.post_body) end
end

walkers["for"] = function(ctx, value)
	local body = value.body.kind == "block" and value.body.body or { value.body };
	add_child(ctx, body, function(child_ctx)
		if value.init then walk(child_ctx, value.init) end
		if value.cond then walk(child_ctx, value.cond) end
		if value.update then walk(child_ctx, value.update) end
	end);
end

walkers["return"] = function(ctx, value)
	if value.val then walk(ctx, value.val) end
end

walk = function(ctx, value, ...)
	if not value then return end
	local walker = walkers[value.kind];
	if not walker then error(value, "resolver does not support AST node '" .. tostring(value.kind) .. "'") end
	return walker(ctx, value, ...);
end

resolve_chunk = function(ctx, body)
	for _, statement in ipairs(body) do walk(ctx, statement) end
	for _, child in ipairs(ctx.children) do force_resolve_child(ctx, child) end
end

--- Resolve a parsed top-level statement list and return its namespace context.
--- @param body node.stm[]
--- @param parent? resolver.context
--- @return resolver.context
local function resolve(body, parent)
	local ctx = new_context(parent);
	resolve_chunk(ctx, body);
	return ctx;
end

return resolve
