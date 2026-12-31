# Semantic TUI styles. Font, size, and remaining ANSI colors come from the terminal.
{ theme }:
let
  c = theme.colors;
  fg = color: { fg = color; };
  bg = color: { bg = color; };
  selected = {
    fg = c.text;
    bg = c.surfaceSelected;
    bold = true;
  };
  accent = {
    fg = c.background;
    bg = c.accent;
    bold = true;
  };
  alternate = {
    fg = c.textMuted;
    bg = c.surface;
  };
  border = fg c.borderStrong;
  iconWhen = condition: text: color: {
    "if" = condition;
    inherit text;
    fg = color;
  };
  separator = {
    open = "";
    close = "";
  };
in
{
  app.overall = {
    fg = c.text;
    bg = c.background;
  };

  mgr = {
    cwd = {
      fg = c.accent;
      bold = true;
    };
    border_style = border;
    find_keyword = {
      fg = c.accent;
      bold = true;
      underline = true;
    };
    find_position = fg c.textMuted;
    symlink_target = {
      fg = c.textMuted;
      italic = true;
    };
    marker_copied = fg c.accent // bg c.accent;
    marker_cut = fg c.dangerText // bg c.dangerText;
    marker_marked = fg c.focus // bg c.focus;
    marker_selected = fg c.accent // bg c.accent;
    count_copied = accent;
    count_cut = fg c.textOnColor // bg c.danger;
    count_selected = accent;
  };

  tabs = {
    active = accent;
    inactive = alternate;
    sep_inner = separator;
    sep_outer = separator;
  };
  mode = {
    normal_main = accent;
    normal_alt = alternate;
    select_main = selected;
    select_alt = alternate;
    unset_main = fg c.textOnColor // bg c.danger;
    unset_alt = alternate;
  };
  indicator = {
    parent = {
      fg = c.textMuted;
      bg = c.surface;
    };
    current = selected;
    preview = {
      fg = c.focus;
      underline = true;
    };
    padding = {
      open = " ";
      close = " ";
    };
  };
  status = {
    overall = fg c.textMuted // bg c.surface;
    sep_left = separator;
    sep_right = separator;
    perm_sep = fg c.borderStrong;
    perm_type = fg c.textMuted;
    perm_read = fg c.text;
    perm_write = fg c.dangerText;
    perm_exec = fg c.accent;
    progress_label = fg c.text // {
      bold = true;
    };
    progress_normal = fg c.background // bg c.accent;
    progress_error = fg c.textOnColor // bg c.danger;
  };
  which = {
    inherit border;
    cand = fg c.accent;
    rest = fg c.textMuted;
    desc = fg c.text;
    separator = " : ";
    separator_style = fg c.borderStrong;
  };
  confirm = {
    inherit border;
    title = fg c.focus;
    body = fg c.text;
    list = fg c.textMuted;
    btn_yes = fg c.textOnColor // bg c.danger // { bold = true; };
    btn_no = selected;
  };
  spot = {
    inherit border;
    title = fg c.focus;
    tbl_col = fg c.accent;
    tbl_cell = selected;
  };
  notify = {
    title_info = fg c.accent;
    title_warn = fg c.warning;
    title_error = fg c.dangerText;
  };
  pick = {
    inherit border;
    active = selected;
    inactive = fg c.textMuted;
  };
  input = {
    inherit border;
    title = fg c.focus;
    value = fg c.text;
    inherit selected;
  };
  cmp = {
    inherit border;
    active = selected;
    inactive = fg c.textMuted;
  };
  tasks = {
    inherit border;
    title = fg c.focus;
    hovered = selected;
  };
  help = {
    inherit border;
    chord = fg c.accent;
    action = fg c.text;
    hovered = selected;
  };

  # Apply semantic colors to the fallback icon rules independently of the
  # terminal's reported light/dark scheme.
  icon = {
    conds = [
      (iconWhen "orphan" "" c.dangerText)
      (iconWhen "link" "" c.textMuted)
      (iconWhen "block" "" "yellow")
      (iconWhen "char" "" "yellow")
      (iconWhen "fifo" "" "yellow")
      (iconWhen "sock" "" "yellow")
      (iconWhen "sticky" "" "yellow")
      (iconWhen "dummy" "" c.dangerText)
      (iconWhen "dir & hovered" "" c.accent)
      (iconWhen "dir" "" c.accent)
      (iconWhen "exec" "" "green")
      (iconWhen "!dir" "" c.textMuted)
    ];
    prepend_exts = [
      {
        name = "txt";
        text = "󰈙";
        fg = c.textMuted;
      }
      {
        name = "log";
        text = "󰌱";
        fg = c.textMuted;
      }
    ];
  };

  # Neutral file names with semantic directory/error colors; retain other
  # upstream file icons and language syntax colors for recognition.
  filetype.rules = [
    {
      mime = "vfs/{absent,stale}";
      fg = c.textMuted;
    }
    {
      url = "*";
      is = "orphan";
      fg = c.dangerText;
    }
    {
      url = "*";
      is = "dummy";
      fg = c.dangerText;
    }
    {
      url = "*/";
      is = "dummy";
      fg = c.dangerText;
    }
    {
      url = "*/";
      fg = c.accent;
      bold = true;
    }
    {
      url = "*";
      is = "exec";
      fg = "green";
    }
  ];
}
