{
  Unraveling Magic - exporta os FormIDs de todos os ingredientes (INGR) da sua load order para
    Data\SKSE\Plugins\StorageUtilData\UnravelingMagic\IngredientForms.json

  Uso:
    1. Copie este arquivo para a pasta "Edit Scripts" do SSEEdit.
    2. Abra o SSEEdit com a sua load order (idioma INGLÊS, para os nomes baterem com o Ingredients.json).
    3. Clique direito em qualquer plugin > Apply Script... > UM_ExportIngredientForms.
  Com Mod Organizer 2 o arquivo vai para a pasta "overwrite"; mova-o para o mod Unraveling Magic.
}
unit UM_ExportIngredientForms;

function Initialize: integer;
var
  i, j: integer;
  f, g, rec, master: IInterface;
  name, plugin, outDir, json: string;
  entries, seen: TStringList;
begin
  entries := TStringList.Create;
  seen := TStringList.Create;
  seen.CaseSensitive := False;

  for i := 0 to FileCount - 1 do begin
    f := FileByIndex(i);
    g := GroupBySignature(f, 'INGR');
    if not Assigned(g) then Continue;
    for j := 0 to ElementCount(g) - 1 do begin
      rec := ElementByIndex(g, j);
      if not IsMaster(rec) then Continue;
      if GetIsDeleted(rec) then Continue;
      name := GetElementEditValues(WinningOverride(rec), 'FULL');
      if name = '' then Continue;
      if seen.IndexOf(name) >= 0 then Continue;
      seen.Add(name);
      master := MasterOrSelf(rec);
      plugin := GetFileName(GetFile(master));
      name := StringReplace(name, '"', '\"', [rfReplaceAll]);
      entries.Add('      "' + name + '|' + plugin + '|0x' + IntToHex(FormID(master) and $FFFFFF, 6) + '"');
    end;
  end;

  json := '{' + #13#10 + '  "stringList": {' + #13#10 + '    "forms": [' + #13#10;
  for i := 0 to entries.Count - 1 do begin
    json := json + entries[i];
    if i < entries.Count - 1 then json := json + ',';
    json := json + #13#10;
  end;
  json := json + '    ]' + #13#10 + '  }' + #13#10 + '}' + #13#10;

  outDir := DataPath + 'SKSE\Plugins\StorageUtilData\UnravelingMagic\';
  ForceDirectories(outDir);
  entries.Clear;
  entries.Text := json;
  entries.SaveToFile(outDir + 'IngredientForms.json');

  AddMessage('[Unraveling Magic] ' + IntToStr(seen.Count) + ' ingredients exported to ' + outDir + 'IngredientForms.json');
  seen.Free;
  entries.Free;
  Result := 0;
end;

end.
