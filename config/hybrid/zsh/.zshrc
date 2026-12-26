# Only Alacritty selects this startup directory. Do not export it to child shells.
typeset +x ZDOTDIR
[[ -o interactive ]] || return
if [[ -t 1 ]] && (( $+commands[fastfetch] )); then
    fastfetch
fi

HISTFILE="$HOME/.zsh_history"
HISTSIZE=20000
SAVEHIST=10000
setopt share_history hist_ignore_dups hist_ignore_space
autoload -Uz compinit
compinit -d "$ZDOTDIR/.zcompdump"
bindkey -e
PROMPT='%F{green}╭─%n@%m%f %F{yellow}in %~%f
%F{green}╰$%f '

ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
    script="/usr/share/zsh/plugins/$plugin/$plugin.zsh"
    [[ ! -r "$script" ]] || source "$script"
done
unset plugin script
