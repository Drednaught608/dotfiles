
" Settings / Definitions {{{

    " Settings
    set nocompatible
    set encoding=utf-8
    set laststatus=2
    set showcmd
    set ruler
    set number
    set relativenumber
    set clipboard=
    set mouse=
    set nrformats-=octal
    let &statusline = '%f%h%m%r [%{&ff}]%{getftime(expand("%:p")) < 0 ? "" : strftime(" (%H:%M %d/%m/%Y)", getftime(expand("%:p")))}%=%l,%c%V %P'
    set shiftwidth=4
    set tabstop=4
    set softtabstop=4
    set autoindent
    set smartindent
    set expandtab
    set scrolloff=10
    set ssl
    set nowrap
    set incsearch
    set ignorecase
    set smartcase
    set showmode
    set showmatch
    set hlsearch
    set fileformats=unix,dos
    set history=10000
    set updatetime=300
    set ttimeout ttimeoutlen=50
    set cursorline
    set colorcolumn=120
    set shortmess-=S
    set autoread
    set hidden
    set wildmenu
    set wildmode=list:longest
    set wildignore=*.docx,*.jpg,*.png,*.gif,*.pdf,*.pyc,*.exe,*.flv,*.img,*.xlsx
    set runtimepath=~/.vim,$VIM/vimfiles,$VIMRUNTIME,$VIM/vimfiles/after,~/.vim/after
    set omnifunc=syntaxcomplete#Complete
    set grepprg=git\ grep\ -n\ --column
    set grepformat=%f:%l:%c:%m,%f:%l%c%m,%f\ \ %l%c%m
    set directory^=$HOME/.vim/swap//
    if !isdirectory(expand($HOME . '/.vim/swap'))
        call mkdir(expand($HOME . '/.vim/swap'), 'p')
    endif
    " Never ask about swap files; warn if one has unsaved changes (8.1.1231 drops clean ones)
    if has('patch-8.1.1231')
        " echomsg, not echo: fits one line (no Enter) and stays in :messages
        function! s:SwapWarn(swap, ...) abort
            " Skip if a later SwapExists deleted it (our own swap file reuses the name)
            if get(swapinfo(a:swap), 'pid', getpid()) != getpid()
                redraw | echohl WarningMsg | echomsg 'Swap file has unsaved changes (:recover)' | echohl None
            endif
        endfunction
        augroup SwapCheck
            autocmd!
            autocmd SwapExists * let v:swapchoice = 'e'
                \ | if get(swapinfo(v:swapname), 'dirty', 1)
                \ |     call timer_start(0, function('s:SwapWarn', [v:swapname]))
                \ | endif
        augroup END
    endif
    if executable("rg")
        set grepprg=rg\ --vimgrep
    endif
    if &shell ==# "sh"
        set shell=bash
    endif

    " Options older Vims don't have, set where they exist
    if exists('+belloff') | set belloff=all | endif
    if exists('+packpath') | set packpath=~/.vim,$VIM/vimfiles,$VIMRUNTIME,$VIM/vimfiles/after,~/.vim/after | endif
    if exists('+termguicolors') && !has('macunix') | set termguicolors | endif

    " Definitions & Misc.
    let mapleader = " "
    let &t_SI = "\e[5 q"
    let &t_EI = "\e[1 q"
    let g:netrw_banner = 0
    let g:netrw_dirhistmax = 0
    let g:netrw_localcopydircmd = "cp -r"
    filetype on
    filetype indent on
    filetype plugin on
    if !exists('g:syntax_on')
        syntax on
    endif
    colorscheme habamax
    highlight ColorColumn ctermbg=gray
    highlight CursorLine cterm=none

"}}}

" Keymappings {{{

    " Leader Mappings
    " A leader that starts no mapping (timeout) does nothing, rather than moving the cursor
    " right; a second leader or Esc cancels at once, without Esc's own mapping (:noh)
    nnoremap <Leader> <Nop>
    xnoremap <Leader> <Nop>
    nnoremap <Leader><Leader> <Nop>
    xnoremap <Leader><Leader> <Nop>
    nnoremap <Leader><Esc> <Nop>
    xnoremap <Leader><Esc> <Nop>
    " Backspace and Delete do nothing outside Insert mode (so they also cancel a leader)
    nnoremap <BS> <Nop>
    xnoremap <BS> <Nop>
    nnoremap <Del> <Nop>
    xnoremap <Del> <Nop>
    nnoremap <Leader>l :pwd<CR>
    " Change the working directory: to home, the buffer's folder, or the top of its Git repo
    nnoremap <silent> <Leader>h :cd ~<Bar>pwd<CR>
    nnoremap <silent> <Leader>Hh :call GoToFolder(0)<CR>
    nnoremap <silent> <Leader>HH :call GoToFolder(1)<CR>
    nnoremap <Leader>b :ls<CR>:b<Space>
    nnoremap <Leader>v :DiffOrig<CR>
    nnoremap <Leader>V :windo diffthis<CR>
    nnoremap <Leader>r viw"hy:%s/<C-r>h\C//g<left><left>
    nnoremap <Leader>R viW"hy:%s/<C-r>h\C//g<left><left>
    xnoremap <Leader>r "hy:%s/<C-r>h\C//g<left><left>
    xnoremap <Leader>y "+y
    xnoremap <Leader>Y "+Y
    nnoremap <silent> <Leader>m :set cursorline!<CR>
    nnoremap <silent> <Leader>n :call ToggleNumberLines("all")<CR>
    nnoremap <silent> <Leader>N :call ToggleNumberLines("friendly")<CR>
    nnoremap <silent> <Leader>e :Explore<CR>
    nnoremap <silent> <Leader>EE :set fileformat?<CR>
    nnoremap <silent> <Leader>Ee :set fileformat?<CR>
    nnoremap <silent> <Leader>Eu :edit ++ff=unix<CR>
    nnoremap <silent> <Leader>Ed :edit ++ff=dos<CR>
    nnoremap <silent> <Leader>Em :edit ++ff=mac<CR>
    nnoremap <silent> <Leader>t :below terminal ++rows=10 ++close bash<CR>
    nnoremap <silent> <Leader>T :silent tabedit %<CR>
    nnoremap <silent> <Leader>o :silent edit ~/.vimrc<CR>
    nnoremap <silent> <Leader>O :source ~/.vimrc<CR>:noh<CR>
    nnoremap <silent> <Leader>go :silent edit ~/.bashrc<CR>
    nnoremap <silent> <Leader>gO :silent edit ~/.vimrc_plugins<CR>
    nnoremap <silent> <Leader>i :silent enew<CR>
    nnoremap <silent> <Leader>I :silent tabnew<CR>
    nnoremap <silent> <Leader>d :call QuietBdelete('bdelete')<CR>
    nnoremap <silent> <Leader>D :call QuietBdelete('bdelete!')<CR>
    nnoremap <silent> <Leader>B :call QuietBdelete('bufdo bdelete')<CR>
    nnoremap <silent> <Leader>y "+y
    nnoremap <silent> <Leader>Y ^"+yg_
    nnoremap <silent> <Leader>p "+p
    nnoremap <silent> <Leader>P "+P
    xnoremap <silent> <Leader>p "+p
    xnoremap <silent> <Leader>P "+P
    nnoremap <silent> <Leader>k K
    xnoremap <silent> <Leader>k K
    nnoremap <silent> <Leader>L :silent %s/\r//g<CR>:noh<CR><C-o>
    nnoremap <silent> <Leader>w :w<CR>
    nnoremap <silent> <Leader>W :w<CR>:!dos2unix "%"<CR><CR>
    nnoremap <silent> <Leader>q :q<CR>
    nnoremap <silent> <Leader>Q :qall!<CR>
    nnoremap <Leader><CR> :make<CR>
    nnoremap <silent> <Leader>c :call ToggleQuickFix()<CR>
    nnoremap <silent> <Leader>C :cclose<CR>:call QuietBdelete('cfdo bdelete')<CR>:silent cfirst<CR>:call QuietBdelete('bdelete')<CR>
    if !exists(':cfdo')
        nnoremap <silent> <Leader>C :echo "Vim cfdo is not supported."<CR>
    endif
    if !has('terminal')
        nnoremap <silent> <Leader>t :echo "Vim terminal is not supported."<CR>
    endif

    " Keyboard Mappings
    nnoremap <silent> <esc> :noh<CR>:echo<CR><esc>
    nnoremap <silent> <PageDown> :silent bnext<CR>
    nnoremap <silent> <PageUp> :silent bprevious<CR>
    nnoremap <silent> <End> :silent bprevious<CR>
    nnoremap <silent> <C-PageUp> :cfirst<CR>zv
    nnoremap <silent> <C-PageDown> :clast<CR>zv
    nnoremap <silent> <S-l> :silent bnext<CR>
    nnoremap <silent> <S-h> :silent bprevious<CR>
    nnoremap <silent> <S-right> :silent bnext<CR>
    nnoremap <silent> <S-left> :silent bprevious<CR>
    nnoremap <silent> <C-right> :silent tabnext<CR>
    nnoremap <silent> <C-left> :silent tabprevious<CR>
    nnoremap <silent> <C-N> :cnext<CR>zv
    nnoremap <silent> <C-P> :cprevious<CR>zv
    nnoremap <C-d> <C-d>zz
    nnoremap <C-u> <C-u>zz
    noremap <S-ScrollWheelUp> 8zh
    noremap <S-ScrollWheelDown> 8zl
    noremap <C-h> <C-w>h
    noremap <C-j> <C-w>j
    noremap <C-k> <C-w>k
    noremap <C-l> <C-w>l
    if has('terminal')
        tnoremap <C-j> <C-w>j
        tnoremap <C-k> <C-w>k
        tnoremap <silent> <PageDown> <C-w>:silent bnext<CR>
        tnoremap <silent> <PageUp> <C-w>:silent bprevious<CR>
        tnoremap <silent> <End> <C-w>:silent bprevious<CR>
        tnoremap <silent> <S-right> <C-w>:silent bnext<CR>
        tnoremap <silent> <S-left> <C-w>:silent bprevious<CR>
        tnoremap <silent> <C-right> <C-w>:silent tabnext<CR>
        tnoremap <silent> <C-left> <C-w>:silent tabprevious<CR>
        tnoremap <C-n> <C-w>N
        tnoremap <esc> <C-w>N
    endif
    nnoremap <C-down> :m .+1<CR>==
    nnoremap <C-up> :m .-2<CR>==
    vnoremap <C-down> :m '>+1<CR>gv=gv
    vnoremap <C-up> :m '<-2<CR>gv=gv
    vnoremap <silent> <C-s> :sort<CR>
    " Visual *: search for the selection (xmap, so a plugin's hook on / searches runs too)
    xmap * y/\V<C-R>=escape(@",'/\')<CR>\C<CR>
    xmap <Leader>* *
    nnoremap U <C-r>
    nnoremap Y ^yg_
    nnoremap J 5j
    nnoremap K 5k
    xnoremap J 5j
    xnoremap K 5k

"}}}

" Autocmds {{{

    " Netrw automatic buffer deletion
    augroup netrw
        autocmd!
        autocmd FileType netrw setlocal bufhidden=wipe
    augroup end

    " Wipe empty [No Name] buffers once no window shows them
    function! s:WipeIfEmpty() abort
        if bufname('%') ==# '' && &buftype ==# '' && !&modified && line('$') == 1 && getline(1) ==# ''
            setlocal bufhidden=wipe
            let b:wipe_if_empty = 1
        elseif exists('b:wipe_if_empty')
            setlocal bufhidden=
            unlet b:wipe_if_empty
        endif
    endfunction
    augroup WipeEmptyBuffers
        autocmd!
        autocmd BufLeave * call s:WipeIfEmpty()
    augroup END

    " Set syntax for custom file formats
    au BufReadPost .bash_* set syntax=bash

    " Reopen files where you left off (defaults.vim does, but a vimrc skips it), except
    " git's commit, rebase and patch edits. On first display, not BufReadPost: plug#end
    " re-adds filetype detection after this, so the filetype isn't set yet at that point
    " Git Bash's /etc/vimrc adds its own version, whose exceptions miss for that reason
    autocmd! BufReadPost *
    augroup RestoreCursor
        autocmd!
        autocmd BufWinEnter * if !exists('b:restored') && line("'\"") >= 1 && line("'\"") <= line('$')
            \ && &filetype !~# 'commit\|rebase\|diff' | execute 'normal! g`"zz' | endif | let b:restored = 1
    augroup END

    " Git commit detection for easy save or quitting
    augroup GitCommitKeys
        autocmd!
        " No swap file for commit messages; delete a leftover one quietly
        autocmd FileType gitcommit setlocal noswapfile
        autocmd SwapExists COMMIT_EDITMSG,MERGE_MSG,SQUASH_MSG,TAG_EDITMSG let v:swapchoice = 'd'
        autocmd FileType gitcommit startinsert! " At the end of the line, like A
        autocmd FileType gitcommit setlocal spell spelllang=en_us
        " Plain underlines: many terminals can't draw undercurl
        autocmd FileType gitcommit highlight SpellBad cterm=bold,underline ctermfg=203 ctermbg=NONE gui=bold,underline guifg=#ff5f5f guibg=NONE guisp=NONE
        autocmd FileType gitcommit highlight SpellCap cterm=underline ctermfg=221 ctermbg=NONE gui=underline guifg=#ffd75f guibg=NONE guisp=NONE
        autocmd FileType gitcommit highlight SpellRare cterm=underline ctermfg=221 ctermbg=NONE gui=underline guifg=#ffd75f guibg=NONE guisp=NONE
        autocmd FileType gitcommit highlight SpellLocal cterm=underline ctermfg=221 ctermbg=NONE gui=underline guifg=#ffd75f guibg=NONE guisp=NONE
        autocmd FileType gitcommit inoremap <buffer> <C-s> <Esc>:wq<CR>
        autocmd FileType gitcommit nnoremap <buffer> <C-s> :wq<CR>
        autocmd FileType gitcommit vnoremap <buffer> <C-s> <Esc>:wq<CR>
        autocmd FileType gitcommit inoremap <buffer> <C-q> <Esc>:%d_<Bar>wq<CR>
        autocmd FileType gitcommit nnoremap <buffer> <C-q> :%d_<Bar>wq<CR>
        autocmd FileType gitcommit vnoremap <buffer> <C-q> <Esc>:%d_<Bar>wq<CR>
        autocmd FileType gitcommit inoremap <buffer> <C-c> <Esc>:%d_<Bar>wq<CR>
        autocmd FileType gitcommit nnoremap <buffer> <C-c> :%d_<Bar>wq<CR>
        autocmd FileType gitcommit vnoremap <buffer> <C-c> <Esc>:%d_<Bar>wq<CR>
    augroup END

"}}}

" Functions {{{

    " Quickfix list toggle with preferred settings
    function! ToggleQuickFix()
        let windows = winnr('$')
        silent cclose
        if winnr('$') == windows
            silent copen
        endif
    endfunction

    " Buffer delete without the file message for the empty buffer left after the last one
    function! QuietBdelete(cmd)
        set shortmess+=F
        try
            execute 'silent' a:cmd
        finally
            set shortmess-=F
        endtry
    endfunction

    " Changes to the buffer's folder: a file's, or a listing's own (netrw keeps its folder in
    " b:netrw_curdir; a dirvish listing's name is its folder, ending in a slash). With repo, to
    " the top of the Git repo that folder is in, if any.
    function! GoToFolder(repo)
        let folder = exists('b:netrw_curdir') ? b:netrw_curdir : expand('%:p:h')
        let top = folder
        while a:repo && getftype(top . '/.git') ==# '' && top !=# fnamemodify(top, ':h')
            let top = fnamemodify(top, ':h')
        endwhile
        execute 'cd' fnameescape(getftype(top . '/.git') ==# '' ? folder : top)
        pwd
    endfunction

    " Line number toggle with different modes for friendly line view or hiding all
    function! ToggleNumberLines(mode)
        if a:mode == "friendly"
            if &number == "nonumber" && &relativenumber == "relativenumber"
                set number
                set norelativenumber
            else
                set number
                set relativenumber!
            endif
        elseif a:mode == "all"
            if &number == "nonumber" || &relativenumber == "norelativenumber"
                set number
                set relativenumber
            else
                set nonumber
                set norelativenumber
            endif
        endif
    endfunction

    " Bash terminal Shortcut aliases
    function! BashTerminal(...)
        let args = a:000
        if args[0] ==# ""
            below terminal ++rows=10 ++close bash
        elseif match(args[0], "^/") == 0
            execute 'below terminal ++rows=10 ++close bash --rcfile ~/.bashrc -ci "cd ' . args[0] . '; exec bash"'
        elseif match(args[0], "^\\.") == 0
            let path = expand("%:p:h") . "/" . args[0]
            execute 'below terminal ++rows=10 ++close bash --rcfile ~/.bashrc -ci "cd ' . path . '; exec bash"'
        else
            execute 'below terminal ++rows=10 bash --rcfile ~/.bashrc -ci "' . args[0] . '"'
        endif
        echo
    endfunction
    command! -nargs=? Terminal call BashTerminal(<q-args>)
    command! -nargs=? Term call BashTerminal(<q-args>)
    if !has('terminal')
        command! -nargs=? Terminal echo "Vim terminal is not supported."
        command! -nargs=? Term echo "Vim terminal is not supported."
    endif
    cabbrev terminal Terminal
    cabbrev term Term

    " DiffOrig, with the saved version colored by your file's syntax (not its filetype, so
    " FileType autocmds don't run there)
    function! s:DiffOrig() abort
        let syntax = &syntax
        vertical new
        setlocal buftype=nofile
        read ++edit #
        0delete _
        let &l:syntax = syntax
        diffthis
        wincmd p
        diffthis
    endfunction
    command! DiffOrig call s:DiffOrig()

"}}}

" gVim settings {{{
    if has("gui_running")
        " No blink at 'timeoutlen' (1000): Windows gVim's blink timer can eat the mapping
        " timeout's timer, leaving a <Leader> pending for seconds
        set gcr=n-v-c:block-Cursor
            \/lCursor-blinkwait600-blinkon500-blinkoff500,ve:ver35-Cursor,o:hor50-Cursor,i-ci:ver25-Cursor
            \/lCursor-blinkwait600-blinkon500-blinkoff500,r-cr:hor20-Cursor
            \/lCursor-blinkwait600-blinkon500-blinkoff500,sm:block-Cursor-blinkwait100-blinkoff500-blinkon500
        highlight Cursor guifg=#222222 guibg=#ffffff
        if has('win64') || has('win32') || has('win16')
            set guifont=JetBrains\ Mono\ NL:h13:cANSI:qDRAFT
            " ConPTY turns Ctrl+H into Backspace: send the code ~/.inputrc binds
            tnoremap <C-h> <Esc>[104;5u
            " 9.1.0050+ drops Ctrl+/ otherwise. A variable, not the test_mswin_event() call in
            " :h w32-experimental-keycode-trans-strategy, which gVim resets after this file
            let $VIM_KEYCODE_TRANS_STRATEGY = 'experimental'
            " The Start menu shortcut starts in scoop's Vim folder: start at home instead
            if getcwd() =~? 'scoop[/\\]apps[/\\]vim[/\\]'
                cd ~
            endif
        elseif has('macunix')
            set guifont=JetBrainsMonoNL-Regular:h13
        else
            set guifont=JetBrains\ Mono\ NL\ 13
        endif
        " A terminal's cursor blinks only on Windows by default: ask for it elsewhere too
        if exists('##TerminalOpen') && !has('win32')
            augroup TerminalBlink
                autocmd!
                autocmd TerminalOpen * call writefile(["\e[1 q"], term_gettty(+expand('<abuf>')), 'b')
            augroup END
        endif
        set guitablabel=%t
        set guioptions-=t
        set laststatus=1
        set backspace=2
        set scrolloff=0
        set guioptions+=!
        set guioptions-=T
        set mouse=a
    endif
"}}}

" Misc. {{{

    " Plugins need 8.0.1394 (TextYankPost, for vim-highlightedyank)
    if has('patch-8.0.1394') && filereadable(expand("~/.vimrc_plugins"))
        source ~/.vimrc_plugins
    endif

"}}}
