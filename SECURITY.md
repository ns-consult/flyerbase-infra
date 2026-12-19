# Security policy

Please do not open a public issue for a security problem in this repository, for
example an IAM binding that grants too much or a workflow that leaks credentials.

Report it privately: open the repository's **Security** tab and choose **Report a
vulnerability**. Only the maintainers can see the report. For problems in the
platform itself, use the same form on
[ns-consult/flyerbase](https://github.com/ns-consult/flyerbase/security).

Never paste state files, `*.tfvars`, kubeconfigs or keys into an issue or pull
request. They are ignored by `.gitignore` for that reason.
