#!/usr/bin/env bash
# Runs PHPCS and (if configured) PHPStan on a Drupal module or theme path,
# through lando or ddev when the project uses them.
#
# Usage: run-checks.sh <path> [--tests]
#   <path>    Module or theme directory, relative to the project root.
#   --tests   Also run PHPUnit on <path>.
# Run from the project root (the directory containing composer.json).
# Exits non-zero if any check fails.

set -u

usage="Usage: run-checks.sh <path-to-module-or-theme> [--tests]"
target=""
run_tests=0
for arg in "$@"; do
  case "$arg" in
    --tests) run_tests=1 ;;
    -*) echo "Unknown option '$arg'. $usage" >&2; exit 2 ;;
    *)
      if [[ -n "$target" ]]; then
        echo "Only one path is allowed; got '$target' and '$arg'. $usage" >&2
        exit 2
      fi
      target="$arg"
      ;;
  esac
done

if [[ -z "$target" ]]; then
  echo "$usage" >&2
  exit 2
fi
if [[ ! -f composer.json ]]; then
  echo "composer.json not found in $(pwd). Run this from the Drupal project root." >&2
  exit 2
fi
if [[ ! -e "$target" ]]; then
  echo "Path '$target' does not exist (relative to $(pwd))." >&2
  exit 2
fi

if [[ -f .lando.yml ]]; then
  php_cmd="lando php"
  env_name="lando"
elif [[ -d .ddev ]]; then
  php_cmd="ddev exec php"
  env_name="ddev"
else
  php_cmd="php"
  env_name="host"
fi
run() { $php_cmd "$@"; }
echo "Environment: $env_name"

failed=()
ran=0

echo
echo "== PHPCS =="
if [[ -x vendor/bin/phpcs ]]; then
  if [[ -f phpcs.xml || -f phpcs.xml.dist || -f .phpcs.xml || -f .phpcs.xml.dist ]]; then
    echo "Using the project's PHPCS ruleset."
    phpcs_args=()
  else
    # Extensions match drupal/coder's recommended list for Drupal code.
    echo "No project ruleset found; using Drupal,DrupalPractice."
    phpcs_args=(--standard=Drupal,DrupalPractice
      --extensions=php,module,inc,install,test,profile,theme,info,yml)
  fi
  ran=$((ran + 1))
  if ! run vendor/bin/phpcs "${phpcs_args[@]}" -p "$target"; then
    failed+=("phpcs (try: $php_cmd vendor/bin/phpcbf ${phpcs_args[*]:+${phpcs_args[*]} }$target)")
  fi
else
  echo "SKIPPED: vendor/bin/phpcs missing. Install with: composer require --dev drupal/coder"
fi

echo
echo "== PHPStan =="
if [[ -f phpstan.neon || -f phpstan.neon.dist ]]; then
  if [[ -x vendor/bin/phpstan ]]; then
    ran=$((ran + 1))
    run vendor/bin/phpstan analyse --no-progress "$target" || failed+=("phpstan")
  else
    echo "SKIPPED: phpstan config found but vendor/bin/phpstan missing. Run composer install."
  fi
else
  echo "SKIPPED: no phpstan.neon or phpstan.neon.dist in project root."
fi

if [[ $run_tests -eq 1 ]]; then
  echo
  echo "== PHPUnit =="
  if [[ -x vendor/bin/phpunit ]]; then
    config_args=()
    if [[ ! -f phpunit.xml && ! -f phpunit.xml.dist ]]; then
      for core in web/core docroot/core core; do
        [[ -f "$core/phpunit.xml" || -f "$core/phpunit.xml.dist" ]] && config_args=(-c "$core") && break
      done
      # Core's config leaves these empty; kernel and functional tests fail without them.
      for var in SIMPLETEST_DB SIMPLETEST_BASE_URL; do
        if [[ -z "$(run -r "echo getenv('$var');")" ]]; then
          echo "WARNING: no project phpunit.xml and $var is not set in the $env_name environment. Kernel and functional tests will fail; unit tests still run."
        fi
      done
    fi
    ran=$((ran + 1))
    run vendor/bin/phpunit "${config_args[@]}" "$target" || failed+=("phpunit")
  else
    echo "SKIPPED: vendor/bin/phpunit missing."
  fi
fi

echo
if [[ ${#failed[@]} -gt 0 ]]; then
  echo "FAILED: ${failed[*]}"
  exit 1
fi
if [[ $ran -eq 0 ]]; then
  echo "NO CHECKS RAN: every check was skipped. Install the missing tools listed above."
  exit 3
fi
echo "All checks that ran passed. Skipped checks are listed above."
