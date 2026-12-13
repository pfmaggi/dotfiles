(use-modules (gnu home)
             (gnu home services)
             (gnu home services shells)
             (gnu packages)
             (gnu services)
             (guix gexp))

(home-environment
  (packages
    (specifications->packages
      '("glibc-locales"
        "guile"
        "chicken"
        "git"
        "tmux"
	"ripgrep"
        "fd"
	"nss-certs"
	"neovim"
	"vim"
	"emacs-zig-mode"
	"emacs-markdown-mode"
	"kanshi")))
  (services
    (list
      (simple-service 'env-vars
                      home-environment-variables-service-type
                      `(("TERMINFO_DIRS" . "$HOME/.guix-home/profile/share/terminfo:/usr/share/terminfo:")
                        ("PATH" . "$HOME/.local/share/mise/shims:$HOME/.local/bin:$HOME/.cargo/bin:$PATH")
                        ("EDITOR" . "emacsclient -nw -a ''")
                        ("VISUAL" . "emacsclient -c -a ''")))
      (service home-bash-service-type
               (home-bash-configuration
                 (guix-defaults? #f)
                 (aliases
                   '(("ls"    . "ls --color=auto")
                     ("grep"  . "grep --color=auto")
                     ("fgrep" . "fgrep --color=auto")
                     ("egrep" . "egrep --color=auto")
                     ("ll"    . "ls -alF")
                     ("la"    . "ls -A")
                     ("l"     . "ls -CF")))
                 (bashrc
                   (list (local-file "dotfiles/bash/bashrc")))))
      (simple-service 'emacs-config
                      home-xdg-configuration-files-service-type
                      `(("emacs/early-init.el" ,(local-file "dotfiles/emacs/early-init.el"))
                        ("emacs/init.el"       ,(local-file "dotfiles/emacs/init.el"))
                        ("systemd/user/emacs.service.d/override.conf"
                         ,(local-file "dotfiles/systemd/emacs-override.conf"))))
      (simple-service 'foot-config
                      home-xdg-configuration-files-service-type
                      `(("foot/foot.ini"       ,(local-file "dotfiles/foot/foot.ini"))))
      (simple-service 'sway-custom-config
                      home-xdg-configuration-files-service-type
                      `(("sway/config.d/99-custom.conf" ,(local-file "dotfiles/sway/99-custom.conf"))
                        ("kanshi/config" ,(local-file "dotfiles/kanshi/config"))))
      (simple-service 'local-scripts
                      home-files-service-type
                      `((".local/bin/clamshell-handler" ,(local-file "dotfiles/sway/clamshell-handler" #:recursive? #t))
                        (".local/bin/random-wallpaper"  ,(local-file "dotfiles/sway/random-wallpaper"  #:recursive? #t))
                        (".local/bin/wwan-toggle"       ,(local-file "dotfiles/sway/wwan-toggle"       #:recursive? #t))))
      (simple-service 'nvim-config
                      home-xdg-configuration-files-service-type
                      `(("nvim/init.lua" ,(local-file "dotfiles/nvim/init.lua"))))
      (simple-service 'vim-config
                      home-files-service-type
                      `((".vimrc" ,(local-file "dotfiles/vim/vimrc"))))
      (simple-service 'tmux-config
                      home-xdg-configuration-files-service-type
                      `(("tmux/tmux.conf" ,(local-file "dotfiles/tmux/tmux.conf"))))
      (simple-service 'git-config
                      home-files-service-type
                      `((".gitconfig"     ,(local-file "dotfiles/git/gitconfig"))))
      (simple-service 'gnupg-config
                      home-files-service-type
                      `((".gnupg/gpg-agent.conf" ,(local-file "dotfiles/gnupg/gpg-agent.conf")))))))
