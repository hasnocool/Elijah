#ifndef ELIJAH_SHELL_HC
#define ELIJAH_SHELL_HC

// Elijah Shell is the default application entry point.
// Input stays on TempleOS GetS() -> GetStr() -> fp_getstr2 -> DocGetStr2.

U0 ElijahShell() {
  U8 line[256],*st,*old_dir;

  "$$GREEN$$ELIJAH SHELL$$FG$$  $$DKGRAY$$(model unloaded)$$FG$$\n";
  "Type $$BROWN$$help$$FG$$ for commands.\n";

  while (TRUE) {
    "$$GREEN$$elijah$$FG$$> ";
    GetS(line,sizeof(line));

    if (!line[0]) {
      // Ignore an empty line.
    } else if (!StrCmp(line,"exit") || !StrCmp(line,"quit")) {
      break;
    } else if (!StrCmp(line,"help")) {
      "$$BLUE$$Elijah Shell commands:$$FG$$\n";
      "  $$BROWN$$help$$FG$$       Show this help.\n";
      "  $$BROWN$$elijah$$FG$$     Load the model and enter the existing chat interface.\n";
      "  $$BROWN$$pwd$$FG$$        Print the current directory.\n";
      "  $$BROWN$$cd [path]$$FG$$  Change directory (no path returns home).\n";
      "  $$BROWN$$ls [mask]$$FG$$ List files in the current directory.\n";
      "  $$BROWN$$exit$$FG$$       Return to the TempleOS command prompt.\n";
      "  $$BROWN$$quit$$FG$$       Alias for exit.\n";
      "The model is not loaded until you enter $$BROWN$$elijah$$FG$$.\n";
      "Inside chat, all existing slash commands remain available; use $$BROWN$$/quit$$FG$$ to return here.\n";
    } else if (!StrCmp(line,"pwd")) {
      st=DirCur;
      if (st) {
        "%s\n",st;
        Free(st);
      } else
        "$$RED$$Unable to read current directory.\\n$$FG$$";
    } else if (!StrCmp(line,"cd")) {
      if (!Cd("~"))
        "$$RED$$Unable to change to home directory.\\n$$FG$$";
    } else if (!StrNCmp(line,"cd ",3)) {
      old_dir=DirCur;
      if (!Cd(line+3)) {
        if (old_dir) Cd(old_dir);
        "$$RED$$Directory change failed; previous directory restored.\\n$$FG$$";
      }
      if (old_dir) Free(old_dir);
    } else if (!StrCmp(line,"ls")) {
      Dir("*",FALSE);
    } else if (!StrNCmp(line,"ls ",3)) {
      Dir(line+3,FALSE);
    } else if (!StrCmp(line,"elijah") || !StrCmp(line,"chat")) {
      ElijahChat(80,0.55,20,0.88,1.12);
      "$$DKGRAY$$[returned to Elijah Shell]$$FG$$\n";
    } else if (line[0]=='/') {
      "Slash commands belong to chat mode. Type $$BROWN$$elijah$$FG$$ to enter chat.\n";
    } else {
      "$$RED$$Unknown command:$$FG$$ %s\n",line;
      "Type $$BROWN$$help$$FG$$ for available commands.\n";
    }
  }

  "$$DKGRAY$$[Elijah Shell closed]$$FG$$\n";
}

#endif
