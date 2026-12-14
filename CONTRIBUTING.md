# Contributing

Thank you for helping. Both code and reports of wrong or missed matches are
welcome.

## Reporting a match problem

Open an [issue](https://github.com/Wildshaker/turkish_search/issues). Please include the
query, the text, the options and aliases used, what happened and what you
expected. Use made-up or public example data.

## Working on the code

```sh
dart pub get
dart format .
dart analyze
dart test
dart test -p node   # also check compiled-to-JavaScript behaviour
```

## Guidelines

- Predictable behaviour comes before finding more matches. A new matching rule
  should come with the false positives it can cause.
- Every change in behaviour needs a test, including a case that must **not**
  match.
- No runtime dependencies.
- Only contribute rules and examples you wrote yourself. Do not add word lists,
  dictionaries or datasets from other sources.
- Keep `README.md` and `doc/README.tr.md` in step.

By contributing you agree that your contribution is licensed under the
[MIT License](LICENSE).
