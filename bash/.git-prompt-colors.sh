# bash-git-prompt picks this file up as the "Custom" theme. It starts from
# the Default theme; only override what differs.
override_git_prompt_colors() {
  GIT_PROMPT_THEME_NAME="Custom"

  # Default theme's start, prefixed with $PROMPT_TAG (set in ~/.bashrc).
  GIT_PROMPT_START_USER="${PROMPT_TAG-}_LAST_COMMAND_INDICATOR_ ${Yellow}${PathShort}${ResetColor}"
}

reload_git_prompt_colors "Custom"
