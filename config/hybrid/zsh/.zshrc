# Only Alacritty selects this startup directory. Do not export it to child shells.
typeset +x ZDOTDIR
[[ -o interactive ]] || return

typeset -U path
path+=("$HOME/.local/bin")
HISTFILE="$HOME/.zsh_history"
HISTSIZE=20000
SAVEHIST=10000
setopt share_history hist_ignore_dups hist_ignore_space
autoload -Uz compinit
compinit -d "$ZDOTDIR/.zcompdump"
bindkey -e
PROMPT='%F{green}╭─%n@%m%f %F{yellow}in %~%f
%F{green}╰$%f '

ZSH_AUTOSUGGEST_STRATEGY=(history)
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
    script="/usr/share/zsh/plugins/$plugin/$plugin.zsh"
    [[ ! -r "$script" ]] || source "$script"
done
unset plugin script

# ZLE reads palette frames only at an interactive prompt. The private FIFO
# accepts RGB digits, never shell commands or arbitrary escape sequences.
_hybrid_colors() {
    local frame latest
    while true; do
        IFS= read -r -t 0 -u "$1" frame || break
        latest=$frame
    done
    if [[ $latest =~ '^[[:xdigit:]]{12}$' ]]; then
        printf '\e]10;#%s\a\e]11;#%s\a' "${latest[1,6]}" "${latest[7,12]}"
        _hybrid_tinted=1
    elif [[ $latest == reset ]]; then
        _hybrid_reset
    fi
}
_hybrid_reset() {
    if [[ $_hybrid_tinted == 1 ]]; then
        printf '\e]110\a\e]111\a'
        _hybrid_tinted=0
    fi
}
_hybrid_close() {
    zle -F $_hybrid_fd
    exec {_hybrid_fd}>&-
    command rm -f -- "$_hybrid_pipe"
}
if [[ -n $ALACRITTY_SOCKET && -n $XDG_RUNTIME_DIR && -n $WAYLAND_DISPLAY && -z $_hybrid_pipe ]]; then
    _hybrid_dir="$XDG_RUNTIME_DIR/hybrid-colors-${WAYLAND_DISPLAY:t}"
    _hybrid_pipe="$_hybrid_dir/$$"
    if command mkdir -p -m 700 -- "$_hybrid_dir" &&
       command mkfifo -m 600 -- "$_hybrid_pipe" && exec {_hybrid_fd}<>"$_hybrid_pipe"; then
        zle -F $_hybrid_fd _hybrid_colors
        autoload -Uz add-zsh-hook
        add-zsh-hook preexec _hybrid_reset
        add-zsh-hook zshexit _hybrid_close
    fi
fi
