home:
[
  "${home}/.codex/sessions"
  "${home}/.codex/generated_images"
  "${home}/.codex/cache"
  "${home}/.claude/projects"
  "${home}/.omp/agent/sessions"
  "${home}/.omp/browser-profiles/*/component_crx_cache"
  "${home}/.pi/agent/sessions"
]
++ import ./chromium-cache-excludes.nix "${home}/.omp/browser-profiles/*/Default"
