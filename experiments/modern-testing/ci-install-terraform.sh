#!/usr/bin/env bash
set -euo pipefail

version="$1"
destination="$2"
case "$version" in
  1.6.6) checksum=d117883fd98b960c5d0f012b0d4b21801e1aea985e26949c2d1ebb39af074f00 ;;
  1.17.3) checksum=c020da3e2b9e6ab1484119034bfe4233aa2b1669fc10e2455edded020ccd0510 ;;
  *) echo "Unsupported Terraform version: $version" >&2; exit 1 ;;
esac

archive="terraform_${version}_linux_amd64.zip"
mkdir -p "$destination"
cd "$destination"
curl --fail --silent --show-error --location --retry 3 \
  "https://releases.hashicorp.com/terraform/$version/$archive" -o "$archive"
echo "$checksum  $archive" | sha256sum --check --strict
unzip -qo "$archive" terraform
