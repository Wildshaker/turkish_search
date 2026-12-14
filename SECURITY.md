# Security

## Supported versions

Only the latest published version receives fixes.

## Reporting a vulnerability

Please report privately through
[GitHub private vulnerability reporting](https://github.com/Wildshaker/turkish_search/security/advisories/new).
Do not open a public issue with details before a fix is available. If private
reporting is not available, open an issue that only asks for a private contact,
without details.

## Scope

The package works on strings in memory. It does not use the network, the file
system or native code. Search time grows with the number and length of the
indexed texts and of the query, so limit the length of untrusted input,
especially on a server.
