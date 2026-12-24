# Discord with Equicord: puts Equicord back after Discord updates itself (see
# ~/.config/singularity/equicord-repatch.sh).
applies() { command -v equicord >/dev/null; }
apply() { systemctl --user enable --now equicord-repatch.path; }
