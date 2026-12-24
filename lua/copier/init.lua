local module = {}

-- "+" is the system clipboard on every OS ("*" is the selection buffer on Linux)
local REG = "+"

local function map(mode, lhs, rhs, opts)
	local options = { remap = false, silent = true }
	if opts then
		options = vim.tbl_extend("force", options, opts)
	end
	vim.keymap.set(mode, lhs, rhs, options)
end

--[[
-- Operator function for `cv`: replace the text covered by the motion with the clipboard.
-- `type` is "char", "line" or "block", as passed by g@.
--]]
function module.replace(type)
	-- As a list, a trailing newline in the clipboard does not become an extra empty line
	local lines = vim.fn.getreg(REG, 1, true)
	if #lines == 0 then
		return
	end

	local srow, scol = unpack(vim.api.nvim_buf_get_mark(0, "["))
	local erow, ecol = unpack(vim.api.nvim_buf_get_mark(0, "]"))

	if type == "line" then
		vim.api.nvim_buf_set_lines(0, srow - 1, erow, false, lines)
	elseif type == "char" then
		-- '] points at the first byte of the last character; include the whole character
		local last = vim.api.nvim_buf_get_lines(0, erow - 1, erow, false)[1]
		local ecol_excl = math.min(ecol + 1 + vim.str_utf_end(last, ecol + 1), #last)
		vim.api.nvim_buf_set_text(0, srow - 1, scol, erow - 1, ecol_excl, lines)
	else
		-- Blockwise: let Vim's visual put handle the block shape
		vim.cmd(('noautocmd keepjumps normal! `[\22`]"%sP'):format(REG))
		return
	end

	vim.api.nvim_win_set_cursor(0, { srow, type == "line" and 0 or scol })
end

--[[
-- Operator function for `cp`: copy the text covered by the motion to the clipboard.
-- Whole lines are copied without the indentation they share and without the final
-- line break (trailing whitespace is kept). Characterwise and blockwise text is
-- copied as is, like `y` does.
--]]
function module.copy(type)
	local start, finish = vim.fn.getpos("'["), vim.fn.getpos("']")

	if type ~= "line" then
		-- "\22" is CTRL-V, the blockwise type
		local regtype = type == "char" and "v" or "\22"
		vim.fn.setreg(REG, vim.fn.getregion(start, finish, { type = regtype, exclusive = false }), regtype)
		return
	end

	local lines = vim.api.nvim_buf_get_lines(0, start[2] - 1, finish[2], false)

	-- Longest whitespace prefix shared by all non-blank lines
	local indent
	for _, line in ipairs(lines) do
		if line:find("%S") then
			local ws = line:match("^%s*")
			if not indent then
				indent = ws
			else
				local n = 0
				while n < #indent and n < #ws and indent:byte(n + 1) == ws:byte(n + 1) do
					n = n + 1
				end
				indent = indent:sub(1, n)
			end
		end
	end
	indent = indent or ""

	for i, line in ipairs(lines) do
		-- Blank lines may have less whitespace than the indent: remove what they share with it
		local n = 0
		while n < #indent and indent:byte(n + 1) == line:byte(n + 1) do
			n = n + 1
		end
		lines[i] = line:sub(n + 1)
	end

	-- Charwise ("v"), so the lines are stored without a line break after the last one
	vim.fn.setreg(REG, lines, "v")

	-- `cpp` keeps the cursor where it was, like `yy` (the `_` motion moved it to the first non-blank)
	if module.cpp_cursor then
		vim.api.nvim_win_set_cursor(0, module.cpp_cursor)
		module.cpp_cursor = nil
	end
end

function module.setup()
	-- cp{motion}: copy to clipboard. Whole lines lose their shared indentation and final line break.
	local function copy_operator()
		vim.o.operatorfunc = "v:lua.require'copier'.copy"
		return "g@"
	end
	map({ "n", "x" }, "cp", function()
		module.cpp_cursor = nil
		return copy_operator()
	end, { expr = true, desc = "Copy to clipboard" })
	-- cpp = cp over [count] lines, as yy is y_
	map("n", "cpp", function()
		module.cpp_cursor = vim.api.nvim_win_get_cursor(0)
		return copy_operator() .. "_"
	end, { expr = true, desc = "Copy line to clipboard without indentation" })

	-- cv{motion}: replace the motion's text with the clipboard (dot-repeatable)
	map({ "n", "x" }, "cv", function()
		vim.o.operatorfunc = "v:lua.require'copier'.replace"
		return "g@"
	end, { expr = true, desc = "Replace with clipboard" })
	map("n", "cvv", '"' .. REG .. "p", { desc = "Paste from clipboard" })
end

return module
