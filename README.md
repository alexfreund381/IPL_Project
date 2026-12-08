# IPL course repository

My Route A work: the Mini compiler
 
- `MiniLang/weekNN-start/`: the starter project with my implementation; my explanations are in `wNN/`

- `MiniLang/weekNN-solution/`: the posted solution, unchanged

- `MiniLang/comparisons/`: **report**, with one file per week (progress note and comparison with the solution)
- `MiniLang/report/`: the report on our language extension (see below)
- `mini8/`: processor notebooks

**Setup:** MSYS2 UCRT64 g++ on `PATH`, CMake, and Python 3.8+ for the tests. `.gitattributes` keeps the `.mini` inputs at LF line endings. Without it, Git on Windows converts them to CRLF and `CHECK_PROJECT.py` rejects them as "changed fixture".

**Build and run** from a week folder:
```
cmake -S . -B build -G "MinGW Makefiles" -DCMAKE_BUILD_TYPE=Debug
cmake --build build
.\build\minic.exe run inputs\acceptance.mini
```

**Tests**, in each week folder:
- Supplied: `inputs/*.mini` (the acceptance program and edge cases) with expected results in `checks/CASES.json`. Run them all with
`python CHECK_PROJECT.py --mode solution --compiler .\build\minic.exe`

- Mine: `wNN/*.mini`. The comments in each file give the command to run (`tokens`, `check` or `run`) and the output I predicted.

**Language extension: compound assignment (`+=`, `-=`, `*=`)**
- Code: `MiniLang/week09-start/src/` (`token.hpp`, `token.cpp`, `lexer.cpp`, `parser.cpp`). The parser rewrites `x += e` as `x = x + e`, so the later phases are unchanged.
- Report: `MiniLang/report/PL-Report.docx` (PDF copy: `PL-Report.pdf`)
- Cases: six programs in `MiniLang/report/cases/` (two ordinary, two boundary, two erroneous), each ending with the command to run and its expected output. Every week's course checker gives the same result with and without the change (weeks 5, 7, 8 and 9 pass in full; see section 4 of the report for weeks 3 and 4). Run guide: Appendix C of the report.
- Regression check: `bash MiniLang/report/regression_check.sh` (from the repository root, in Git Bash) compares the compiler from before and after the change on every existing program, in every mode.

**Submissions:** each week's submission commit is tagged `weekNN-submission` (e.g. `week03-submission`), and the project (language extension and report) is tagged `project-submission`. List them with `git tag`, view one with `git checkout week03-submission`, or find them under **Tags** on GitHub.


