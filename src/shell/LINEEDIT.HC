// FILE: src/shell/LINEEDIT.HC
// Bounded Elijah-local line editor using TempleOS native key input and raw text output.
// No global KeyDevAdd hook is installed.

U0 ElijahShellDrawInput(U8 *prompt,U8 *line,I64 len,I64 cursor,U8 *suggestion) {
  I64 i,prompt_len=StrLen(prompt),available,view_start,shown,row_start,suggest_len,old_attr;
  available=text.cols-prompt_len-1;
  if (available<1) available=1;
  view_start=0;
  if (cursor>=available) view_start=cursor-available+1;
  shown=len-view_start;
  if (shown>available) shown=available;

  RawPutChar('\r');
  row_start=text.raw_col;
  old_attr=Fs->text_attr;
  Fs->text_attr=BLACK<<4+GREEN;
  for (i=0;i<prompt_len;i++) RawPutChar(prompt[i]);
  Fs->text_attr=old_attr;
  for (i=0;i<shown;i++) RawPutChar(line[view_start+i]);
  suggest_len=0;
  if (suggestion && cursor==len) {
    old_attr=Fs->text_attr;
    Fs->text_attr=BLACK<<4+DKGRAY;
    while (suggestion[suggest_len] && shown+suggest_len<available) {
      RawPutChar(suggestion[suggest_len]);
      suggest_len++;
    }
    Fs->text_attr=old_attr;
  }
  // Clear the remainder so shorter edits never leave stale characters.
  for (i=shown+suggest_len;i<available;i++) RawPutChar(' ');

  text.raw_col=row_start+prompt_len+cursor-view_start;
  RawPutChar(0x7F);
}

U0 ElijahShellCommitInput(U8 *prompt,U8 *line) {
  I64 i;
  // Commit to DolDoc scrollback; escape every dollar to prevent markup parsing.
  DocPrint(NULL,"$$GREEN$$");
  for (i=0;prompt[i];i++) {
    if (prompt[i]==36) DocPrint(NULL,"$$");
    else DocPrint(NULL,"%c",prompt[i]);
  }
  DocPrint(NULL,"$$FG$$");
  for (i=0;line[i];i++) {
    if (line[i]==36) DocPrint(NULL,"$$");
    else DocPrint(NULL,"%c",line[i]);
  }
  DocPrint(NULL,"\n");
}

// TRUE means Enter submitted. Escape cancels the current line.
Bool ElijahShellReadLine(ElijahShellState *sh,U8 *prompt,U8 *line,I64 cap) {
  I64 ch,sc,len=0,cursor=0,i;
  U8 suggestion[ELIJAH_SHELL_LINE_CAP];
  Bool old_raw=Raw(ON),done=FALSE,submitted=FALSE;
  if (!line || cap<2) {
    Raw(old_raw);
    return FALSE;
  }
  line[0]=0;
  ElijahShellSuggest(sh,line,suggestion,sizeof(suggestion));
  ElijahShellDrawInput(prompt,line,len,cursor,suggestion);

  while (!done) {
    // TempleOS InGetKey and native editors use GetKey as a blocking input read.
    ch=GetKey(&sc);
    if (sc&(SCF_KEY_DESC|SCF_KEY_UP)) continue;

    if (ch==0) {
      switch (sc.u8[0]) {
        case SC_CURSOR_LEFT:
          if (cursor>0) cursor--;
          break;
        case SC_CURSOR_RIGHT:
          if (cursor<len) cursor++;
          else if (ElijahShellSuggest(sh,line,suggestion,sizeof(suggestion))) {
            for (i=0;suggestion[i] && len<cap-1;i++)
              line[len++]=suggestion[i];
            line[len]=0;
            cursor=len;
            ElijahShellHistoryEdited(sh);
          }
          break;
        case SC_HOME:
          cursor=0;
          break;
        case SC_END:
          cursor=len;
          break;
        case SC_CURSOR_UP:
          if (ElijahShellHistoryUp(sh,line)) {
            len=StrLen(line);
            cursor=len;
          }
          break;
        case SC_CURSOR_DOWN:
          if (ElijahShellHistoryDown(sh,line)) {
            len=StrLen(line);
            cursor=len;
          }
          break;
        case SC_DELETE:
          if (cursor<len) {
            for (i=cursor;i<len;i++) line[i]=line[i+1];
            len--;
            ElijahShellHistoryEdited(sh);
          }
          break;
      }
    } else if (ch=='\t') {
      if (ElijahShellComplete(line,cap,&cursor)) {
        len=StrLen(line);
        ElijahShellHistoryEdited(sh);
      }
    } else if (ch=='\n' || ch=='\r') {
      submitted=TRUE;
      done=TRUE;
    } else if (ch==CH_BACKSPACE) {
      if (cursor>0) {
        for (i=cursor-1;i<len;i++) line[i]=line[i+1];
        cursor--;
        len--;
        ElijahShellHistoryEdited(sh);
      }
    } else if (ch==CH_ESC || ch==CH_SHIFT_ESC) {
      line[0]=0;
      len=cursor=0;
      done=TRUE;
    } else if (Bt(char_bmp_printable,ch) && !(sc&(SCF_CTRL|SCF_ALT))) {
      if (len<cap-1) {
        for (i=len;i>cursor;i--) line[i]=line[i-1];
        line[cursor++]=ch;
        len++;
        line[len]=0;
        ElijahShellHistoryEdited(sh);
      }
    }

    if (!done) {
      line[len]=0;
      ElijahShellSuggest(sh,line,suggestion,sizeof(suggestion));
      ElijahShellDrawInput(prompt,line,len,cursor,suggestion);
    }
  }

  Raw(old_raw);
  ElijahShellCommitInput(prompt,line);
  return submitted;
}
