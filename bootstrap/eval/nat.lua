
--- @class nat.type.struct
--- @field kind "struct" | "union"
--- @field nmsp nat.namespace
--- @field fields { name?: string, type: nat.type }[]

--- @class nat.type.func
--- @field kind "func"
--- @field nmsp nat.namespace
--- @field ret nat.type
--- @field params { name?: string, pass?: "ref" | "own", type: nat.type }[]

--- @class nat.type.ptr
--- @field kind "gcptr" | "uptr"
--- @field nmsp nat.namespace
--- @field dst? nat.type

--- @class nat.type.arr
--- @field kind "arr"
--- @field nmsp nat.namespace
--- @field dst? nat.type
--- @field size? integer If nil, the runtime array value must contain the size

--- @class nat.type.int
--- @field kind "int"
--- @field nmsp nat.namespace
--- @field signed boolean
--- @field size integer In bytes

--- @class nat.type.float
--- @field kind "float"
--- @field nmsp nat.namespace
--- @field size integer In bytes

--- @class nat.type.basic
--- @field kind "nmsp" | "decl" | "tag"
--- @field nmsp nat.namespace

--- @alias nat.type
--- | nat.type.struct
--- | nat.type.func
--- | nat.type.ptr
--- | nat.type.arr
--- | nat.type.int
--- | nat.type.float
--- | nat.type.basic

--- @class nat.decl.overload
--- @field type nat.type
--- @field val any

--- @alias nat.decl table<string, nat.decl.overload>

--- @class nat.namespace
--- @field parent? nat.namespace
--- @field decls table<string, nat.decl>

local nat = {};

--- @param self nat.decl
--- @param type nat.type
--- @param val any
--- @param overwrite boolean
function nat.decl_set(self, type, val, overwrite)
	local key = nat.type_key(type);
	if self[key] then
		if overwrite then self[key].val = val end
		return false;
	end

	self[key] = { type = type, val = val };
	return true;
end
--- @param self nat.decl
--- @param type nat.type
--- @return nat.decl.overload?
function nat.decl_get(self, type)
	return self[nat.type_key(type)];
end

--- @param name string
function nat.nmsp_get(self, name)
	if not self.decls[name] then
		if self.parent then return nat.nmsp_get(self.parent, name) end
		return nil;
	end

	return self.decls[name];
end
--- @param name string
--- @param overwrite? boolean = false
function nat.nmsp_decl(self, name, overwrite)
	if not overwrite then
		local res = nat.nmsp_get(self, name);
		if res then return res end
	end

	self.decls[name] = {};
	return self.decls[name];
end

--- @param a nat.type
--- @param b nat.type
function nat.type_eq(a, b)
	if a.kind ~= b.kind then return false end

	if a.kind == "struct" or a.kind == "union" then
		--- @cast a nat.type.struct
		--- @cast b nat.type.struct

		if #a.fields ~= #b.fields then return false end

		for i, field in ipairs(a.fields) do
			local other_field = b.fields[i]
			if field.type ~= other_field.type then return false end
		end
	elseif a.kind == "func" then
		--- @cast a nat.type.func
		--- @cast b nat.type.func

		if a.ret ~= b.ret then return false end

		if #a.params ~= #b.params then return false end

		for i, param in ipairs(a.params) do
			local other_param = b.params[i]
			if param.name ~= other_param.name then return false end
			if param.pass ~= other_param.pass then return false end
			if param.type ~= other_param.type then return false end
		end
	elseif a.kind == "gcptr" or a.kind == "uptr" then
		--- @cast a nat.type.ptr
		--- @cast b nat.type.ptr

		if a.dst ~= b.dst then return false end
	elseif a.kind == "arr" then
		--- @cast a nat.type.arr
		--- @cast b nat.type.arr

		if a.dst ~= b.dst then return false end
		if a.size ~= b.size then return false end
	elseif a.kind == "int" then
		--- @cast a nat.type.int
		--- @cast b nat.type.int

		if a.signed ~= b.signed then return false end
		if a.size ~= b.size then return false end
	elseif a.kind == "float" then
		--- @cast a nat.type.float
		--- @cast b nat.type.float

		if a.size ~= b.size then return false end
	elseif a.kind == "tag" then
		-- Two tags must be reference-equal
		return false;
	end

	return true;
end
--- @param self nat.type
function nat.type_key(self)
	if self.kind == "struct" or self.kind == "union" then
		--- @cast self nat.type.struct
		local field_keys = {};
		for _, field in ipairs(self.fields) do
			table.insert(field_keys, nat.type_key(field.type));
		end

		if self.kind == "union" then
			return "(" .. table.concat(field_keys, ",") .. ")";
		else
			return "{" .. table.concat(field_keys, ",") .. "}";
		end
	elseif self.kind == "func" then
		--- @cast self nat.type.func
		local param_keys = {};
		for _, param in ipairs(self.params) do
			table.insert(param_keys, nat.type_key(param.type));
		end

		return "func(" .. table.concat(param_keys, ",") .. ")" .. nat.type_key(self.ret);
	elseif self.kind == "arr" then
		--- @cast self nat.type.arr
		return "[" .. (self.size and tostring(self.size) or "") .. "]" .. nat.type_key(self.dst);
	elseif self.kind == "gcptr" or self.kind == "uptr" then
		--- @cast self nat.type.ptr
		if self.kind == "gcptr" then
			return "^" .. (self.dst and nat.type_key(self.dst) or "void");
		else
			return "!" .. (self.dst and nat.type_key(self.dst) or "void");
		end
	elseif self.kind == "int" then
		--- @cast self nat.type.int
		return (self.signed and "i" or "u") .. self.size;
	elseif self.kind == "float" then
		--- @cast self nat.type.float
		return "f" .. self.size;
	elseif self.kind == "tag" then
		return ("tag(%p)"):format(self);
	else
		return self.kind;
	end
end

return nat;
