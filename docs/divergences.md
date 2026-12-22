Every place where nimaki knowingly behaves differently from Pele at the pin, with the reason
([decision 0003](#0003-pele-at-the-pin-is-the-specification-and-its-npm-package-is-the-oracle)).
Anything not listed here must be identical, byte for byte.

### Text that is not UTF-8

`render` and `detectType` read a byte that is not UTF-8 as U+FFFD, the replacement character, as
the browser's `TextDecoder` does
([decision 0016](#0016-regular-expressions-as-pele-writes-them-on-nim-regex)). A JavaScript
string cannot hold such a byte, so there is no Pele behaviour to copy; the nearest thing, a lone
surrogate, is dropped by Pele's `esc`, and is dropped by nimaki's too.

### Half of an emoji

A regular expression in JavaScript reads UTF-16 code units: without the `u` flag, `.` or a
negated class such as `[^"]` can match the first half of a character outside the Basic
Multilingual Plane (most emoji) and stop there. nimaki reads code points, so the same pattern
takes the whole character. No case of difftest or of the fuzzer draws differently because of it;
`tests/test_jsregex.nim` finds three of its probe strings where JavaScript stops inside an emoji,
and leaves them out of its comparison.
Where Pele counts in UTF-16 on purpose (`/\W/g` in use case ids, the fill character of a treemap
format), the port keeps a hand-written scanner that counts the same way.
One model shows the difference: in a sequence diagram's `link A: 😀@ url`, with an emoji right before
the `@`, Pele leaves half of it in the link's name and nimaki leaves none. The drawing is the same.

### Captures inside a repeated group

In JavaScript a capture inside a repeated group, such as `(?:(a)|b)+`, is reset at each turn of
the repeat; in nitely's `regex` it keeps the last value it had. No pattern of Pele at the pin has
such a capture, and the wrapper's tests would show one that appears.

### Gantt dates are in UTC

Pele reads and writes the dates of a gantt chart in the time zone of the computer it runs on.
nimaki uses UTC everywhere ([decision 0012](#0012-javascript-s-date-is-a-time-value-in-nim-local-time-is-utc-and-its-parser-is-v8-s)), so a chart does not depend on where it
is drawn. Difftest runs Pele with `TZ=UTC`. With another time zone Pele itself draws one or two of
the 25 gantt charts of its corpus differently (tried with Rome, New York and Kolkata, 22 December
2026).

### Options that Pele does not have

`standalone` writes the colours in the drawing, for programs that are not browsers
([decision 0025](#0025-options-that-pele-does-not-have-off-unless-asked-for)). Without it nothing changes.
