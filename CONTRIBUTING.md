# Contributing to flyerbase-infra

This repo holds the OpenTofu that provisions clusters for
[Flyerbase](https://github.com/ns-consult/flyerbase). Platform manifests and Helm
charts live in that repo, and its [contributing guide](https://github.com/ns-consult/flyerbase/blob/main/CONTRIBUTING.md)
and [code of conduct](https://github.com/ns-consult/flyerbase/blob/main/CODE_OF_CONDUCT.md)
apply here too.

- Keep a PR to one change. CI runs `tofu fmt -check`, `validate` and the offline
  module tests; run them locally first (see [Tests](README.md#tests)).
- Pull requests from forks get no cloud credentials, so they run the offline checks
  only. A maintainer runs the plan.
- Never commit state, `*.tfvars` or keys. Use `*.tfvars.example` for samples.
- Sign off your commits (`git commit -s`) to certify the
  [Developer Certificate of Origin](https://developercertificate.org/).
