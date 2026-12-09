#ifndef ELIJAH_SHELL_HC
#define ELIJAH_SHELL_HC

// Elijah Shell is the default application entry point.
// Input stays on TempleOS GetS() -> GetStr() -> fp_getstr2 -> DocGetStr2.

U0 ElijahShell() {
  U8 line[256];

  "$$GREEN$$ELIJAH SHELL$$FG$$  $$DKGRAY$$(model unloaded)$$FG$$\n";
  "Type $$BROWN$$help$$FG$$ for commands.\n";

  while (TRUE) {
    "$$GREEN$$elijah$$FG$$> ";
    GetS(line,sizeof(line));

    if (!line[0])
      continue;

    if (!StrCmp(line,"exit") || !StrCmp(line,"quit"))
      break;

    if (!StrCmp(line,"help")) {
      "$$BLUE$$Elijah Shell commands:$$FG$$\n";
      "  $$BROWN$$help$$FG$$       Show this help.\n";
      "  $$BROWN$$elijah$$FG$$     Load the model and enter the existing chat interface.\n";
      "  $$BROWN$$exit$$FG$$       Return to the TempleOS command prompt.\n";
      "  $$BROWN$$quit$$FG$$       Alias for exit.\n";
      "The model is not loaded until you enter $$BROWN$$elijah$$FG$$.\n";
      "Inside chat, all existing slash commands remain available; use $$BROWN$$/quit$$FG$$ to return here.\n";
      continue;
    }

    if (!StrCmp(line,"elijah") || !StrCmp(line,"chat")) {
      ElijahChat(80,0.55,20,0.88,1.12);
      "$$DKGRAY$$[returned to Elijah Shell]$$FG$$\n";
      continue;
    }

    if (line[0]=='/') {
      "Slash commands belong to chat mode. Type $$BROWN$$elijah$$FG$$ to enter chat.\n";
      continue;
    }

    "$$RED$$Unknown command:$$FG$$ %s\n",line;
    "Type $$BROWN$$help$$FG$$ for available commands.\n";
  }

  "$$DKGRAY$$[Elijah Shell closed]$$FG$$\n";
}

#endif
