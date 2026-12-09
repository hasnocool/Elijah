// FILE: src/shell/TESTS.HC
// Deterministic shell-core tests. No model or inference allocations are used.

Bool ElijahShellSelfTest() {
  ElijahShellState sh;
  U8 line[ELIJAH_SHELL_LINE_CAP],out[ELIJAH_SHELL_LINE_CAP],suffix[ELIJAH_SHELL_LINE_CAP];
  I64 i;
  Bool okay=TRUE;

  ElijahShellInit(&sh);
  ElijahShellHistoryAdd(&sh,"help");
  ElijahShellHistoryAdd(&sh,"stats");
  StrCpy(line,"draft");
  if (!ElijahShellHistoryUp(&sh,line) || StrCmp(line,"stats")) okay=FALSE;
  if (!ElijahShellHistoryUp(&sh,line) || StrCmp(line,"help")) okay=FALSE;
  if (!ElijahShellHistoryDown(&sh,line) || StrCmp(line,"stats")) okay=FALSE;
  if (!ElijahShellHistoryDown(&sh,line) || StrCmp(line,"draft")) okay=FALSE;

  ElijahShellInit(&sh);
  for (i=0;i<40;i++) {
    StrPrint(line,"cmd%d",i);
    ElijahShellHistoryAdd(&sh,line);
  }
  if (sh.history_count!=ELIJAH_SHELL_HISTORY_CAP) okay=FALSE;
  line[0]=0;
  if (!ElijahShellHistoryUp(&sh,line) || StrCmp(line,"cmd39")) okay=FALSE;

  if (!ElijahShellNormalize("temperature 0.55",out,sizeof(out)) ||
      StrCmp(out,"/temp 0.55")) okay=FALSE;
  if (!ElijahShellNormalize("/stats",out,sizeof(out)) ||
      StrCmp(out,"/stats")) okay=FALSE;
  if (ElijahShellNormalize("ordinary chat",out,sizeof(out))) okay=FALSE;
  if (!ElijahShellNormalize("exit",out,sizeof(out)) ||
      StrCmp(out,"/quit")) okay=FALSE;

  StrCpy(line,"he");
  i=StrLen(line);
  if (!ElijahShellComplete(line,sizeof(line),&i) || StrCmp(line,"help ")) okay=FALSE;
  StrCpy(line,"to");
  i=StrLen(line);
  if (!ElijahShellComplete(line,sizeof(line),&i) || StrCmp(line,"top")) okay=FALSE;

  ElijahShellInit(&sh);
  ElijahShellHistoryAdd(&sh,"help");
  StrCpy(line,"he");
  if (!ElijahShellSuggest(&sh,line,suffix,sizeof(suffix)) ||
      StrCmp(suffix,"lp")) okay=FALSE;

  if (okay) {
    "$$GREEN$$[shell tests: PASS]$$FG$$\n";
  } else {
    "$$RED$$[shell tests: FAIL]$$FG$$\n";
  }
  return okay;
}
