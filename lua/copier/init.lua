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
-- `cpp`: copy [count] lines to the clipboard without their common indentation
-- and without the final line break. Trailing whitespace is kept.
--]]
function module.copy_lines()
	local row = vim.api.nvim_win_get_cursor(0)[1]
	local last = math.min(row + vim.v.count1 - 1, vim.api.nvim_buf_line_count(0))
	local lines = vim.api.nvim_buf_get_lines(0, row - 1, last, false)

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
end

function module.setup()
	-- cp{motion}: copy to clipboard. `y` is already an operator, so counts, motions,
	-- and char/line/block types all work as they do for `y`.
	map({ "n", "x" }, "cp", '"' .. REG .. "y", { desc = "Copy to clipboard" })
	map("n", "cpp", module.copy_lines, { desc = "Copy line to clipboard without indentation" })

	-- cv{motion}: replace the motion's text with the clipboard (dot-repeatable)
	map({ "n", "x" }, "cv", function()
		vim.o.operatorfunc = "v:lua.require'copier'.replace"
		return "g@"
	end, { expr = true, desc = "Replace with clipboard" })
	map("n", "cvv", '"' .. REG .. "p", { desc = "Paste from clipboard" })
end

return module
