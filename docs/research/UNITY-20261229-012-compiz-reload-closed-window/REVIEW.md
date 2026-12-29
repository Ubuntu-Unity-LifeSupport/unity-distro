# Challenger on UNITY-20261229-012, 2026-12-29: APPROVE WITH CHANGES (paper and rows; nothing wrong found in the code)
1. Missing step: who drops the last hold. At a switch to low graphics the animation plugin goes and the closed window keeps its hold (unity-lowgfx.ini has no animation). Put into the design.
2. Three more rows (a, b, c). Taken.
3. The dump is covered (pluginclasshandler.h:294 no size check; window.cpp:68, 80).
4. workarounds.cpp:707: the explanation holds in the code, unproven for that crash.
5. The five questions: no pointer found that is worse off than today; destroyRefCnt -1 is harmless; nothing destroys a window during the reload; no other way to a reload; > 0 is right.
6. The alternative is worse: XDamageCreate and property reads on id 0; get creates a missing object again on the next paint.
Not checked: the dump itself, other libraries' main loops, restack and dodge chains in full.
