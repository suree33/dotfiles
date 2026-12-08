{ lib, ... }:
{
  # ask は config.json に書き込むので、store へのリンクにせず適用のたびに上書きコピーする
  home.activation.askConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run install -Dm600 ${./config.json} "$HOME/.config/ask/config.json"
  '';
}
