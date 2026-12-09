// FILE: src/shell/SHELL.HC
// Elijah-local shell core. This module deliberately has no model dependency.

#define ELIJAH_SHELL_LINE_CAP 256
#define ELIJAH_SHELL_HISTORY_CAP 32

class ElijahShellState {
  U8 history[ELIJAH_SHELL_HISTORY_CAP][ELIJAH_SHELL_LINE_CAP];
  I64 history_head;       // next insertion slot
  I64 history_count;      // valid entries, capped at HISTORY_CAP
  I64 history_pos;        // -1 means not browsing; 0 is newest
  Bool history_browsing;
  U8 history_draft[ELIJAH_SHELL_LINE_CAP];
};

// Bounded copy; always NUL-terminates when cap > 0.
U0 ElijahShellCopy(U8 *dst, U8 *src, I64 cap) {
  I64 i=0;
  if (cap<=0) return;
  if (!src) {
    dst[0]=0;
    return;
  }
  while (i<cap-1 && src[i]) {
    dst[i]=src[i];
    i++;
  }
  dst[i]=0;
}

// Initialize only shell-owned state. Does not touch ElijahSess or model state.
U0 ElijahShellInit(ElijahShellState *sh) {
  MemSet(sh,0,sizeof(ElijahShellState));
  sh->history_pos=-1;
}

// Add a completed command to bounded history.
// Empty commands and consecutive duplicates are ignored.
U0 ElijahShellHistoryAdd(ElijahShellState *sh,U8 *line) {
  I64 last;
  if (!line || !line[0]) return;
  if (sh->history_count) {
    last=(sh->history_head+ELIJAH_SHELL_HISTORY_CAP-1)%ELIJAH_SHELL_HISTORY_CAP;
    if (!StrCmp(sh->history[last],line)) return;
  }
  ElijahShellCopy(sh->history[sh->history_head],line,ELIJAH_SHELL_LINE_CAP);
  sh->history_head=(sh->history_head+1)%ELIJAH_SHELL_HISTORY_CAP;
  if (sh->history_count<ELIJAH_SHELL_HISTORY_CAP)
    sh->history_count++;
  sh->history_pos=-1;
  sh->history_browsing=FALSE;
}

// Move toward older history. On first use, preserve the user's current draft.
Bool ElijahShellHistoryUp(ElijahShellState *sh,U8 *line) {
  I64 idx;
  if (!sh->history_count) return FALSE;
  if (!sh->history_browsing) {
    ElijahShellCopy(sh->history_draft,line,ELIJAH_SHELL_LINE_CAP);
    sh->history_browsing=TRUE;
    sh->history_pos=0;
  } else if (sh->history_pos+1<sh->history_count) {
    sh->history_pos++;
  } else {
    return FALSE;
  }
  idx=(sh->history_head+ELIJAH_SHELL_HISTORY_CAP-1-sh->history_pos)%ELIJAH_SHELL_HISTORY_CAP;
  ElijahShellCopy(line,sh->history[idx],ELIJAH_SHELL_LINE_CAP);
  return TRUE;
}

// Move toward newer history; leaving newest restores the original draft.
Bool ElijahShellHistoryDown(ElijahShellState *sh,U8 *line) {
  I64 idx;
  if (!sh->history_browsing) return FALSE;
  if (sh->history_pos==0) {
    ElijahShellCopy(line,sh->history_draft,ELIJAH_SHELL_LINE_CAP);
    sh->history_pos=-1;
    sh->history_browsing=FALSE;
    return TRUE;
  }
  sh->history_pos--;
  idx=(sh->history_head+ELIJAH_SHELL_HISTORY_CAP-1-sh->history_pos)%ELIJAH_SHELL_HISTORY_CAP;
  ElijahShellCopy(line,sh->history[idx],ELIJAH_SHELL_LINE_CAP);
  return TRUE;
}

// Editing a recalled command starts a new draft on the next history navigation.
U0 ElijahShellHistoryEdited(ElijahShellState *sh) {
  sh->history_browsing=FALSE;
  sh->history_pos=-1;
}

// Match a bare command name only when followed by whitespace or end-of-line.
Bool ElijahShellCommandIs(U8 *line,U8 *name,I64 name_len) {
  if (StrLen(line)<name_len) return FALSE;
  if (MemCmp(line,name,name_len)) return FALSE;
  return line[name_len]==0 || line[name_len]==' ' || line[name_len]=='\t';
}


#define ELIJAH_SHELL_COMMAND_COUNT 17

U0 ElijahShellCommandNames(U8 **names) {
  names[0]="help";
  names[1]="reset";
  names[2]="stats";
  names[3]="bench";
  names[4]="kv";
  names[5]="simd";
  names[6]="temperature";
  names[7]="topk";
  names[8]="topp";
  names[9]="rep";
  names[10]="len";
  names[11]="system";
  names[12]="raw";
  names[13]="god";
  names[14]="exit";
  names[15]="quit";
  names[16]="shelltest";
}

// Complete only the first command token. Ambiguous prefixes extend to their
// longest common prefix; a unique complete command receives a trailing space.
Bool ElijahShellComplete(U8 *line,I64 cap,I64 *cursor) {
  U8 *names[ELIJAH_SHELL_COMMAND_COUNT];
  I64 i,j,n,match_count=0,min_len=ELIJAH_SHELL_LINE_CAP,common_len,prefix_len;
  I64 match_idx=-1;
  ElijahShellCommandNames(names);
  n=StrLen(line);
  if (*cursor!=n || cap<=n+1) return FALSE;
  for (i=0;i<n;i++)
    if (line[i]==' ' || line[i]=='\\t') return FALSE;
  prefix_len=n;
  for (i=0;i<ELIJAH_SHELL_COMMAND_COUNT;i++) {
    if (StrLen(names[i])>=prefix_len && !MemCmp(line,names[i],prefix_len)) {
      match_count++;
      match_idx=i;
      if (StrLen(names[i])<min_len) min_len=StrLen(names[i]);
    }
  }
  if (!match_count) return FALSE;
  common_len=min_len;
  for (j=prefix_len;j<common_len;j++) {
    U8 ch=names[match_idx][j];
    for (i=0;i<ELIJAH_SHELL_COMMAND_COUNT;i++) {
      if (StrLen(names[i])>=prefix_len && !MemCmp(line,names[i],prefix_len) && names[i][j]!=ch) {
        common_len=j;
        break;
      }
    }
    if (common_len==j) break;
  }
  for (i=prefix_len;i<common_len && n<cap-1;i++)
    line[n++]=names[match_idx][i];
  line[n]=0;
  *cursor=n;
  if (match_count==1 && n==StrLen(names[match_idx]) && n<cap-1) {
    line[n++]=' ';
    line[n]=0;
    *cursor=n;
  }
  return TRUE;
}

// Return the newest history suffix whose entry starts with the current input.
Bool ElijahShellSuggest(ElijahShellState *sh,U8 *line,U8 *suffix,I64 cap) {
  I64 i,n,idx;
  suffix[0]=0;
  if (sh->history_browsing || !line[0] || cap<2) return FALSE;
  n=StrLen(line);
  for (i=0;i<sh->history_count;i++) {
    idx=(sh->history_head+ELIJAH_SHELL_HISTORY_CAP-1-i)%ELIJAH_SHELL_HISTORY_CAP;
    if (StrLen(sh->history[idx])>n && !MemCmp(sh->history[idx],line,n)) {
      ElijahShellCopy(suffix,sh->history[idx]+n,cap);
      return suffix[0]!=0;
    }
  }
  return FALSE;
}
\n// Map ergonomic shell names onto the existing slash-command implementation.
// Unknown non-slash input remains ordinary chat text. Existing slash commands
// pass through unchanged, preserving the legacy command parser and semantics.
// Return TRUE when the line is a command or exit request.
Bool ElijahShellNormalize(U8 *line,U8 *out,I64 out_cap) {
  U8 *target=NULL;
  I64 prefix=0,rest=0,i=0;
  if (!line || !out || out_cap<=0) return FALSE;
  out[0]=0;

  if (line[0]=='/') {
    ElijahShellCopy(out,line,out_cap);
    return TRUE;
  }

  if (ElijahShellCommandIs(line,"help",4)) { target="/help"; prefix=4; }
  else if (ElijahShellCommandIs(line,"reset",5)) { target="/reset"; prefix=5; }
  else if (ElijahShellCommandIs(line,"stats",5)) { target="/stats"; prefix=5; }
  else if (ElijahShellCommandIs(line,"bench",5)) { target="/bench"; prefix=5; }
  else if (ElijahShellCommandIs(line,"kv",2)) { target="/kv"; prefix=2; }
  else if (ElijahShellCommandIs(line,"simd",4)) { target="/simd"; prefix=4; }
  else if (ElijahShellCommandIs(line,"temperature",11)) { target="/temp"; prefix=11; }
  else if (ElijahShellCommandIs(line,"topk",4)) { target="/topk"; prefix=4; }
  else if (ElijahShellCommandIs(line,"topp",4)) { target="/topp"; prefix=4; }
  else if (ElijahShellCommandIs(line,"rep",3)) { target="/rep"; prefix=3; }
  else if (ElijahShellCommandIs(line,"len",3)) { target="/len"; prefix=3; }
  else if (ElijahShellCommandIs(line,"system",6)) { target="/sys"; prefix=6; }
  else if (ElijahShellCommandIs(line,"raw",3)) { target="/raw"; prefix=3; }
  else if (ElijahShellCommandIs(line,"god",3)) { target="/god"; prefix=3; }
  else if (ElijahShellCommandIs(line,"shelltest",9)) { target="/shelltest"; prefix=9; }
  else if (!StrCmp(line,"exit") || !StrCmp(line,"quit")) {
    ElijahShellCopy(out,"/quit",out_cap);
    return TRUE;
  } else {
    return FALSE;
  }

  // Preserve the original argument tail byte-for-byte after the command name.
  while (line[prefix]==' ' || line[prefix]=='\t') prefix++;
  rest=StrLen(line+prefix);
  while (target[i] && i<out_cap-1) {
    out[i]=target[i];
    i++;
  }
  if (rest && i<out_cap-1) out[i++]=' ';
  while (rest>0 && i<out_cap-1) {
    out[i]=line[prefix++];
    i++;
    rest--;
  }
  out[i]=0;
  return TRUE;
}
