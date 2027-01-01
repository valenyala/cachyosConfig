# Temporary files

- Use `$PWD/.tmp` (in the directory the session started in) for all temporary
  files: scripts, logs, clones, downloads, build output. Use it instead of `/tmp`
  and instead of the session scratchpad directory. `/tmp` is a 16 GB tmpfs here,
  and large builds fill it.
- Create it with `mkdir -p .tmp && echo '*' > .tmp/.gitignore`, so git never
  sees it.
- When the session's work is finished, stop any background job still using it and
  delete all of it with `rm -rf` on its absolute path. Move anything worth keeping
  somewhere else first. If another session is open in the same directory, delete
  only what this one created.
- A SessionEnd hook (`~/.claude/tmp-cleanup.sh`) deletes `.tmp` as a fallback when
  the last session in the directory ends. It needs the `.gitignore` above to
  recognise the folder.
