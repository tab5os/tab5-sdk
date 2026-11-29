# {{name}}

`{{id}}`, an app for Tab5OS.

```sh
tab5 check              # manifest, permissions, Lua syntax
tab5 run --watch        # push to the paired Tab5 and relaunch on every save
tab5 logs -f            # print() output
tab5 test               # run the selfcheck command, exit non-zero on FAIL
tab5 pack && tab5 sign  # dist/{{id}}-<version>.tba and .sig
```
