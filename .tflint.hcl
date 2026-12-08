# TFLint configuration. Uses the built-in Terraform ruleset; no plugins to download.
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}
