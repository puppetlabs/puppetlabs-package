# --whatprovides resolves virtual names (vim -> vim-enhanced) but not NAME.ARCH (emacs-filesystem.noarch)
yum_set_provided_package() {
  provided_package="$(rpm -q --whatprovides "$name")" || provided_package="$(rpm -q "$name")" || provided_package=
}

# yum expects NAME-VERSION.ARCH, so NAME.ARCH plus a version must not become NAME.ARCH-VERSION
yum_set_full_name() {
  if [[ ! $version ]]; then
    full_name="$name"
  elif [[ $name =~ ^(.+)\.(noarch|x86_64|i686|aarch64|ppc64le|ppc64|s390x|armv7hl)$ ]]; then
    full_name="${BASH_REMATCH[1]}-${version}.${BASH_REMATCH[2]}"
  else
    full_name="${name}-${version}"
  fi
}

# $1 = string literal to feed to rpm -q. include json formatting
# Use --queryformat to make a json object with status and version
# yum returns non-zero if the package isn't installed
yum_status() {
  rpm -q --queryformat "$1" "$provided_package"
}

# Determine if newer package is available to mirror the ruby/puppet implementation
yum_check_latest() {
  installed="$(yum_status "%{VERSION}-%{RELEASE}" "$provided_package")" || success '{ "status": "uninstalled", "version": "" }'
  candidate=($(yum check-update --quiet "${name}" | grep "^${name}"))

  # format of check-update is <package_name> <release>
  # i.e rpm.x86_64 4.11.3-35.el7
  if [[ $candidate && $installed != ${candidate[1]} ]]; then
    cmd_status="$(yum_status \
      "{ \"status\": \"installed\", \"version\": \"$installed\", \"latest\": \"${candidate[1]}\" \}")"
  else
      cmd_status="$(yum_status '\{ "status": "installed", "version": "%{VERSION}-%{RELEASE}" \}')" || {
        cmd_status='{ "status": "uninstalled", "version": "" }'
      }
  fi

  success "$cmd_status"
}
