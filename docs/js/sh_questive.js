// SHJS language definition for Questive (.qv) source.
// Covers the tokens qvc's lexer accepts: // line comments, double-quoted
// strings (one line, no escapes), $variables, decimal integers and the
// keywords from its parser.  Keywords are positional in Questive, so
// declaration keywords only count when a name follows them: `picture` in
// `picture = beach_picture;` is a property.
if (! this.sh_languages) {
  this.sh_languages = {};
}
sh_languages['questive'] = [
  [
    [
      /\/\//g,
      'sh_comment',
      1
    ],
    [
      /"/g,
      'sh_string',
      2
    ],
    [
      /\b(?:object|room|picture|view|var|let|on)\b(?=[ \t]+[A-Za-z_$])/g,
      'sh_keyword',
      -1
    ],
    [
      /\b(?:if|else|true|false)\b/g,
      'sh_keyword',
      -1
    ],
    [
      /\$[A-Za-z_][A-Za-z0-9_]*/g,
      'sh_variable',
      -1
    ],
    [
      /\b[0-9]+\b/g,
      'sh_number',
      -1
    ],
    [
      /[A-Za-z_][A-Za-z0-9_]*(?=[ \t]*\()/g,
      'sh_function',
      -1
    ],
    [
      /\{|\}/g,
      'sh_cbracket',
      -1
    ],
    [
      /!|%|\*|\(|\)|-|\+|=|<|>|;|,|\.|\/|&|\|/g,
      'sh_symbol',
      -1
    ]
  ],
  [
    [
      /$/g,
      null,
      -2
    ]
  ],
  [
    [
      /"/g,
      'sh_string',
      -2
    ],
    [
      /$/g,
      null,
      -2
    ]
  ]
];
