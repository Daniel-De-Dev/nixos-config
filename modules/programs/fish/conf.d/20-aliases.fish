# Directory Listing
alias ls 'eza --icons=auto --group-directories-first'
alias ll 'eza -l -g --icons=auto --group-directories-first --git'
alias la 'eza -a -l -g --icons=auto --group-directories-first --git'
alias tree 'eza --tree --icons=auto --group-directories-first'

# Standard Utilities
# TODO: Evaluate bat 0.27's --sanitize=auto for interactive viewing of
# untrusted text (including terminal control and bidi characters). Preserve
# raw bytes for scripts/pipes via command cat; test --wrap=word, streaming
# bat -u and automatic theme/syntax caching before adding custom setup.
# Test SHA-256 repository diff markers where relevant.
alias cat bat
alias grep rg
alias vim nvim
