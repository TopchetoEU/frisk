--- @class eval.namespace
--- @field owner eval.chunk If writting from a different chunk, you must duplicate the namespace
--- @field private _names table<string, eval.decl[]>
--- @field private _children table<string, eval.namespace>
local namespace = {};
namespace.__index = namespace;

--- @param us? eval.chunk
function namespace:owned(us)
	if us and self.owner ~= us then
		return self:copy(us);
	else
		return self;
	end
end

--- @param name string
--- @param value eval.decl
function namespace:decl_override(name, value)
	self._names[name] = value;
end
--- @param name string
--- @param value eval.decl
function namespace:decl_overload(name, value)
	self._names[name] = self._names[name] or {};
	table.insert(self._names[name], value);
end

--- @param name string
--- @param nmsp eval.namespace
function namespace:child_override(name, nmsp)
	self._children[name] = nmsp;
end
function namespace:child_overload(name, nmsp)
	if self._children[name] then
		self._children[name]:assign_overload(nmsp);
	else
		self._children[name] = nmsp;
	end
end

--- @param src eval.namespace
function namespace:assign_override(src)
	for k, v in pairs(src._names) do
		self:decl_override(k, v);
	end
	for k, v in pairs(src._children) do
		self:child_override(k, v);
	end
end
--- @param src eval.namespace
function namespace:assign_overload(src)
	for k, v in pairs(src._names) do
		self:decl_overload(k, v);
	end
	for k, v in pairs(src._children) do
		self:child_overload(k, v);
	end
end

--- @param name string
--- @param writer? eval.chunk
--- @return eval.namespace[] namespaces
--- @return eval.decl[] overloads
function namespace:resolve(name, writer)
	local namespaces = {};
	local overloads = {};

	local curr = self;
	while curr ~= nil do
		if curr._children[name] then
			table.insert(namespaces, curr._children[name]:owned(writer));
		end
		if curr._names[name] then
			table.move(curr._names[name], 1, #curr._names[name], #overloads + 1, overloads);
		end

		curr = curr._children["outer"];
	end

	return namespaces, overloads;
end

--- @param owner eval.chunk
function namespace:copy(owner)
	local res = setmetatable({ owner = owner, _names = {}, _children = {} }, namespace);

	for k, v in pairs(self._names) do
		res._names[k] = v;
	end
	for k, v in pairs(self._children) do
		res._children[k] = v:copy(owner);
	end

	return res;
end
