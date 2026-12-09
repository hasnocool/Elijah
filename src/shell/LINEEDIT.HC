// FILE: src/shell/LINEEDIT.HC
// Bounded Elijah-local line editor using TempleOS native key input and raw text output.
// No global KeyDevAdd hook is installed.

U0 ElijahShellDrawInput(U8 *prompt,U8 *line,I64 len,I64 cursor,I64 old_len) {
  I64 i,prompt_len=StrLen(prompt);
  RawPutChar('\r');
  for (i=0;i<prompt_len;i++) RawPutChar(prompt[i]);
  for (i=0;i<len;i++) RawPutChar(line[i]);
  for (i=len;i<old_len;i++) RawPutChar(' ');
  // TempleOS raw text cursor uses a linear cell offset across wrapped rows.
  text.raw_col=prompt_len+cursor;
  RawPutChar(0x7F);
}

// Read and edit one bounded line. TRUE means Enter submitted the line.
// Escape clears/cancels the current line and returns FALSE.
Bool ElijahShellReadLine(ElijahShellState *sh,U8 *prompt,U8 *line,I64 cap) {
  I64 ch,sc,len=0,cursor=0,old_len=0,i;
  Bool old_raw=Raw(ON),done=FALSE,submitted=FALSE;
  if (!line || cap<2) {
    Raw(old_raw);
    return FALSE;
  }
  line[0]=0;
  ElijahShellDrawInput(prompt,line,len,cursor,old_len);

  while (!done) {
    // GetKey is TempleOS's blocking foreground input primitive. The native
    // EdLite editor uses GetKey(&sc,FALSE,TRUE); the simpler one-argument
    // form is also used by TempleOS's InGetKey and game input loops.
    ch=GetKey(&sc);

    // Key-description events are metadata, not user input.
    if (sc&SCF_KEY_DESC) continue;

    if (ch==0) {
      switch (sc.u8[0]) {
        case SC_CURSOR_LEFT:
          if (cursor>0) cursor--;
          break;
        case SC_CURSOR_RIGHT:
          if (cursor<len) cursor++;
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
          }
          break;
      }
    } else if (ch=='\n' || ch=='\r') {
      RawPutChar('\n');
      submitted=TRUE;
      done=TRUE;
    } else if (ch==CH_BACKSPACE) {
      if (cursor>0) {
        for (i=cursor-1;i<len;i++) line[i]=line[i+1];
        cursor--;
        len--;
      }
    } else if (ch==CH_ESC || ch==CH_SHIFT_ESC) {
      line[0]=0;
      len=cursor=0;
      RawPutChar('\r');
      for (i=0;i<StrLen(prompt);i++) RawPutChar(prompt[i]);
      for (i=0;i<old_len;i++) RawPutChar(' ');
      RawPutChar('\n');
      done=TRUE;
    } else if (Bt(char_bmp_printable,ch) && !(sc&(SCF_CTRL|SCF_ALT))) {
      if (len<cap-1) {
        for (i=len;i>cursor;i--) line[i]=line[i-1];
        line[cursor++]=ch;
        len++;
        line[len]=0;
      }
    }

    if (!done) {
      line[len]=0;
      ElijahShellDrawInput(prompt,line,len,cursor,old_len);
      if (len>old_len) old_len=len;
    }
  }

  Raw(old_raw);
  return submitted;
}
