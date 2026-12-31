# Directory Listing
alias ls 'eza --icons=auto --group-directories-first'
alias ll 'eza -l -g --icons=auto --group-directories-first --git'
alias la 'eza -a -l -g --icons=auto --group-directories-first --git'
alias tree 'eza --tree --icons=auto --group-directories-first'

# Standard Utilities
if status is-interactive
    function cat --wraps cat --description 'View files with bat in the terminal'
        if isatty stdout
            command bat --sanitize=auto --wrap=word $argv
        else
            command cat $argv
        end
    end
end

alias grep rg
