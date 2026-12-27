# frozen_string_literal: true

# Rules: https://github.com/markdownlint/markdownlint/blob/main/docs/RULES.md
all

# Prettier decides these
exclude_rule "MD005" # Inconsistent indentation for list items at the same level
exclude_rule "MD007" # Unordered list indentation
exclude_rule "MD009" # Trailing spaces
exclude_rule "MD029" # Ordered list item prefix
exclude_rule "MD030" # Spaces after list markers

# These don't suit how the site is built
exclude_rule "MD002" # First header should be h1: layouts add the h1 to posts
exclude_rule "MD031" # Blank lines around fences: adding them changes list spacing
exclude_rule "MD033" # Inline HTML: used for forms and embeds
exclude_rule "MD034" # Bare URLs: also flags every youtube tag
exclude_rule "MD040" # Fences need a language: plain output doesn't have one
exclude_rule "MD041" # First line should be h1: the title is in front matter

# These are up to the author
exclude_rule "MD013" # Line length
exclude_rule "MD014" # Dollar signs before commands
exclude_rule "MD026" # Trailing punctuation in header
exclude_rule "MD036" # Emphasis used instead of a header

# The same heading can appear under different parents
rule "MD024", allow_different_nesting: true
