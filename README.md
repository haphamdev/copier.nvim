This is a very minimal NeoVim plugin to smoothly copy and paste using System clipboard

## Installation

With `lazy.nvim`:

```lua
{
  "haphamdev/copier.nvim",
  config = function()
    require("copier").setup()
  end,
},

```

With `vim.pack`:

```lua
vim.pack.add({ "https://github.com/haphamdev/copier.nvim" })
require("copier").setup()
```

No dependencies. Requires Neovim 0.10 or newer.

## Usage

In Normal or Visual mode, use `cp` to copy to and `cv` to paste from your system clipboard. `cp` and `cv` are operators, which means you can combine them with motions. For example: `cviw` to paste and overwrite the word under cursor, or `cpfa` to copy text from the cursor until the next letter `a`.

- When `cp` copies whole lines (`V` mode, or a line motion such as `cpj` or `cpip`), it removes the indentation the lines share and the final line break
- `cpp` to copy the current line the same way (takes a count: `3cpp`)
- `cvv` to paste at current position
- `cv` is dot-repeatable
