{
  Unraveling Magic - cria o UnravelingMagic.esp (com flag ESL) do zero.

  Registros criados (FormIDs fixos, os scripts Papyrus dependem deles):
    0xE00        MISC  UM_ResearchJournal   "Research Journal"
    0xE01..0xE0A MISC  UM_Essence<Nome>     "Essence of <Nome>" (mesma ordem do Config.json)
    0xE10        FLST  UM_AlembicList       UM_Alembic + alembics dos masters oficiais
    0xE11        MISC  UM_Alembic           "Alembic" (item próprio do mod)
    0xE20        QUST  UM_MainQuest         Start Game Enabled + scripts UM_Main, UM_Registry, UM_Alchemy, UM_Magic, UM_MCM
    0xE30        MGEF  UM_TrackerEffect     efeito constante invisível com o script UM_InvTracker
    0xE31        SPEL  UM_TrackerAbility    habilidade (dada ao jogador pelo UM_Main) que acompanha o inventário
    0xE40        FLST  UM_SpellList         as magias do Spells.json, na mesma ordem (o Papyrus confere pelo nome)
    0xE41        FLST  UM_PaperList         "Roll of Paper" dos masters oficiais
    0xE42        FLST  UM_InkList           "Inkwell" dos masters oficiais
    0xE43        FLST  UM_BurnedBookList    "Burned Book" dos masters oficiais (artefato de 200 XP)
    0xE44        MISC  UM_CrypticBook       "Cryptic Book" (artefato de 400 XP)
    0xE45        FLST  UM_VendorLists       listas "Use All" do estoque dos vendedores de tomos (magos da corte,
                                            Faculdade, Talvas): o Papyrus põe papel/tinta nelas e o estoque
                                            repõe junto com o resto, a cada 48 h
    0xE46        FLST  UM_LootLists         listas de tomos de loot (idem)
    0xE50        MGEF  UM_BurnoutEffect     efeito da doença (script UM_BurnoutEffect: Cure Disease zera o burnout)
    0xE51        SPEL  UM_BurnoutDisease    doença "Arcane Burnout" (aparece com burnout >= 50% do limite)
    0xE60        LVLI  UM_LootBoss          Use All: E62 + E63 -> entra nos baús de chefe
    0xE61        LVLI  UM_LootChest         Use All: E64 + E65 -> entra nos baús comuns de masmorra
    0xE62        LVLI  UM_LootCrypticBoss   Cryptic Book, 10% (o Papyrus troca pela chance do Config.json)
    0xE63        LVLI  UM_LootBurnedBoss    Burned Book, 20%
    0xE64        LVLI  UM_LootCrypticChest  Cryptic Book, 2%
    0xE65        LVLI  UM_LootBurnedChest   Burned Book, 6%
    0xE66        LVLI  UM_LootBurnedBarrel  Burned Book, 2% -> entra nos barris e sacos
  Nenhum container é alterado aqui: a DLL acrescenta UM_LootBoss, UM_LootChest e UM_LootBurnedBarrel
  aos baús, barris e sacos quando o jogo carrega (SKSE\Plugins\UnravelingMagic\Containers\*.ini).
  Assim o mod não sobrescreve o loot que outros mods põem nos mesmos containers.

  Uso:
    1. Copie este arquivo para a pasta "Edit Scripts" do SSEEdit.
    2. Abra o SSEEdit carregando só Skyrim.esm, Update.esm, Dawnguard.esm, HearthFires.esm e Dragonborn.esm.
    3. Clique direito em Skyrim.esm > Apply Script... > UM_BuildPlugin.
    4. Feche o SSEEdit e confirme o salvamento do UnravelingMagic.esp.
  Com MO2 o arquivo vai para "overwrite"; mova-o para o mod "Unraveling Magic".
}
unit UM_BuildPlugin;

const
  PLUGIN_NAME = 'UnravelingMagic.esp';
  // mesma ordem do Spells.json (se a ordem mudar, o Papyrus ainda acha cada magia pelo nome)
  SPELL_NAMES = 'Bane of the Undead|Blizzard|Bound Battleaxe|Bound Bow|Bound Sword|Calm|Candlelight|Chain Lightning|Circle of Protection|Clairvoyance|Close Wounds|Conjure Ash Spawn|Conjure Dremora Lord|Conjure Familiar|Conjure Flame Atronach|Conjure Frost Atronach|Conjure Storm Atronach|Dead Thrall|Detect Dead|Detect Life|Dragonhide|Dread Zombie|Ebonyflesh|Equilibrium|Fast Healing|Fire Rune|Fire Storm|Fireball|Firebolt|Flame Cloak|Flame Thrall|Flames|Frenzy|Frost Cloak|Frost Rune|Frost Thrall|Frostbite|Fury|Grand Healing|Greater Ward|Guardian Circle|Heal Other|Healing|Healing Hands|Ice Spike|Ice Storm|Icy Spear|Incinerate|Invisibility|Ironflesh|Lesser Ward|Lightning Bolt|Lightning Cloak|Lightning Rune|Lightning Storm|Magelight|Mass Paralysis|Mayhem|Muffle|Oakflesh|Pacify|Paralyze|Raise Zombie|Rally|Reanimate Corpse|Revenant|Soul Trap|Sparks|Steadfast Ward|Stendarr''s Aura|Stoneflesh|Storm Thrall|Sun Fire|Telekinesis|Thunderbolt|Turn Greater Undead|Turn Lesser Undead|Turn Undead|Vampire''s Bane|Wall of Flames|Wall of Frost|Wall of Storms|Waterbreathing';
  // listas "Use All" que os baús de estoque dos vendedores de tomos sorteiam inteiras a cada reposição
  VENDOR_LVLI = 'LItemSpellTomes00AllSpells|LItemSpellTomes00AllAlteration|LItemSpellTomes00AllConjuration|LItemSpellTomes00AllDestruction|LItemSpellTomes00AllIllusion|LItemSpellTomes00AllRestoration';
  LOOT_LVLI = 'LItemSpellTomes25Spells|LItemSpellTomes50Spells|LItemSpellTomes75Spells';

var
  plugin: IInterface;
  trackerSpell: IInterface;

function FindFile(fname: string): IInterface;
var
  i: integer;
begin
  Result := nil;
  for i := 0 to FileCount - 1 do
    if SameText(GetFileName(FileByIndex(i)), fname) then begin
      Result := FileByIndex(i);
      Exit;
    end;
end;

function IsOfficialMaster(fname: string): boolean;
begin
  fname := LowerCase(fname);
  Result := (fname = 'skyrim.esm') or (fname = 'update.esm') or (fname = 'dawnguard.esm')
    or (fname = 'hearthfires.esm') or (fname = 'dragonborn.esm');
end;

function FindByFullName(f: IInterface; sig, fullName: string): IInterface;
var
  g, r: IInterface;
  i: integer;
begin
  Result := nil;
  if not Assigned(f) then Exit;
  g := GroupBySignature(f, sig);
  if not Assigned(g) then Exit;
  for i := 0 to ElementCount(g) - 1 do begin
    r := ElementByIndex(g, i);
    if SameText(GetElementEditValues(r, 'FULL'), fullName) then begin
      Result := r;
      Exit;
    end;
  end;
end;

// Primeiro modelo de um BOOK cujo caminho contém "journal" (ou qualquer livro).
function FindJournalModel(f: IInterface): string;
var
  g, r: IInterface;
  i: integer;
  m: string;
begin
  Result := '';
  g := GroupBySignature(f, 'BOOK');
  if not Assigned(g) then Exit;
  for i := 0 to ElementCount(g) - 1 do begin
    r := ElementByIndex(g, i);
    m := GetElementEditValues(r, 'Model\MODL');
    if m <> '' then begin
      if Result = '' then Result := m;
      if Pos('journal', LowerCase(m)) > 0 then begin
        Result := m;
        Exit;
      end;
    end;
  end;
end;

function ModelOfIngredient(skyrim: IInterface; ingName: string): string;
var
  r: IInterface;
begin
  Result := '';
  r := FindByFullName(skyrim, 'INGR', ingName);
  if Assigned(r) then Result := GetElementEditValues(r, 'Model\MODL');
end;

function GetGroup(sig: string): IInterface;
begin
  Result := GroupBySignature(plugin, sig);
  if not Assigned(Result) then Result := Add(plugin, sig, True);
end;

function NewRecord(sig, edid: string; objId: integer): IInterface;
var
  fid: Cardinal;
begin
  Result := Add(GetGroup(sig), sig, True);
  fid := GetLoadOrderFormID(Result);
  SetLoadOrderFormID(Result, fid - (fid and $FFF) + objId);
  SetElementEditValues(Result, 'EDID', edid);
end;

function NewMisc(edid, fullName, model: string; value: integer; objId: integer): IInterface;
begin
  Result := NewRecord('MISC', edid, objId);
  SetElementEditValues(Result, 'FULL', fullName);
  if model <> '' then begin
    Add(Result, 'Model', True);
    SetElementEditValues(Result, 'Model\MODL', model);
  end;
  Add(Result, 'DATA', True);
  SetElementEditValues(Result, 'DATA\Value', IntToStr(value));
  SetElementEditValues(Result, 'DATA\Weight', '0.1');
end;

procedure AttachScripts(rec: IInterface; names: string);
var
  vmad, scripts, s: IInterface;
  sl: TStringList;
  i: integer;
  reuseFirst: boolean;
begin
  vmad := Add(rec, 'VMAD', True);
  SetElementNativeValues(vmad, 'Version', 5);
  SetElementNativeValues(vmad, 'Object Format', 2);
  scripts := ElementByPath(vmad, 'Scripts');
  if not Assigned(scripts) then scripts := Add(vmad, 'Scripts', True);
  sl := TStringList.Create;
  sl.CommaText := names;
  for i := 0 to sl.Count - 1 do begin
    reuseFirst := False;
    if (i = 0) and (ElementCount(scripts) = 1) then
      if GetElementEditValues(ElementByIndex(scripts, 0), 'ScriptName') = '' then
        reuseFirst := True;
    if reuseFirst then
      s := ElementByIndex(scripts, 0)
    else
      s := ElementAssign(scripts, HighInteger, nil, False);
    SetElementEditValues(s, 'ScriptName', sl[i]);
    SetElementEditValues(s, 'Flags', 'Local');
  end;
  sl.Free;
end;

// Tenta vários caminhos (separados por "|") até achar o campo. Avisa se nenhum existir.
function TrySetEdit(e: IInterface; paths, value: string): boolean;
var
  sl: TStringList;
  i: integer;
  el: IInterface;
begin
  Result := False;
  sl := TStringList.Create;
  sl.Delimiter := '|';
  sl.StrictDelimiter := True;
  sl.DelimitedText := paths;
  for i := 0 to sl.Count - 1 do begin
    el := ElementByPath(e, sl[i]);
    if Assigned(el) then begin
      SetEditValue(el, value);
      Result := True;
      Break;
    end;
  end;
  if not Result then AddMessage('  WARNING: field not found: ' + paths);
  sl.Free;
end;

function TrySetNative(e: IInterface; paths: string; value: integer): boolean;
var
  sl: TStringList;
  i: integer;
  el: IInterface;
begin
  Result := False;
  sl := TStringList.Create;
  sl.Delimiter := '|';
  sl.StrictDelimiter := True;
  sl.DelimitedText := paths;
  for i := 0 to sl.Count - 1 do begin
    el := ElementByPath(e, sl[i]);
    if Assigned(el) then begin
      SetNativeValue(el, value);
      Result := True;
      Break;
    end;
  end;
  if not Result then AddMessage('  WARNING: field not found: ' + paths);
  sl.Free;
end;

function ReadPath(e: IInterface; paths: string): string;
var
  sl: TStringList;
  i: integer;
  el: IInterface;
begin
  Result := '(not found)';
  sl := TStringList.Create;
  sl.Delimiter := '|';
  sl.StrictDelimiter := True;
  sl.DelimitedText := paths;
  for i := 0 to sl.Count - 1 do begin
    el := ElementByPath(e, sl[i]);
    if Assigned(el) then begin
      Result := GetEditValue(el);
      Break;
    end;
  end;
  sl.Free;
end;

// Efeito constante, invisível, com o script UM_InvTracker + habilidade que o aplica no jogador.
procedure BuildTracker;
var
  mgef, spel, effs, eff: IInterface;
begin
  mgef := NewRecord('MGEF', 'UM_TrackerEffect', $E30);
  SetElementEditValues(mgef, 'FULL', 'Unraveling Magic');
  if not Assigned(ElementByPath(mgef, 'Magic Effect Data')) then Add(mgef, 'Magic Effect Data', True);
  if not Assigned(ElementByPath(mgef, 'Magic Effect Data\DATA - Data')) and not Assigned(ElementByPath(mgef, 'DATA - Data')) then
    Add(mgef, 'DATA', True);
  // Hide in UI | No Duration | No Magnitude | No Area | No Death Dispel
  TrySetNative(mgef, 'Magic Effect Data\DATA - Data\Flags|Magic Effect Data\DATA\Flags|DATA - Data\Flags|DATA\Flags', $10008E00);
  TrySetEdit(mgef, 'Magic Effect Data\DATA - Data\Archtype|Magic Effect Data\DATA\Archtype|DATA - Data\Archtype|DATA\Archtype|Magic Effect Data\DATA - Data\Archetype|DATA\Archetype', 'Script');
  TrySetEdit(mgef, 'Magic Effect Data\DATA - Data\Casting Type|Magic Effect Data\DATA\Casting Type|DATA - Data\Casting Type|DATA\Casting Type', 'Constant Effect');
  TrySetEdit(mgef, 'Magic Effect Data\DATA - Data\Delivery|Magic Effect Data\DATA\Delivery|DATA - Data\Delivery|DATA\Delivery', 'Self');
  TrySetEdit(mgef, 'Magic Effect Data\DATA - Data\Magic Skill|Magic Effect Data\DATA\Magic Skill|DATA - Data\Magic Skill|DATA\Magic Skill', 'None');
  TrySetEdit(mgef, 'Magic Effect Data\DATA - Data\Resist Value|Magic Effect Data\DATA\Resist Value|DATA - Data\Resist Value|DATA\Resist Value', 'None');
  AttachScripts(mgef, 'UM_InvTracker');
  AddMessage('  tracker effect: archtype=' + ReadPath(mgef, 'Magic Effect Data\DATA - Data\Archtype|Magic Effect Data\DATA\Archtype|DATA - Data\Archtype|DATA\Archtype')
    + ' casting=' + ReadPath(mgef, 'Magic Effect Data\DATA - Data\Casting Type|Magic Effect Data\DATA\Casting Type|DATA - Data\Casting Type|DATA\Casting Type')
    + ' delivery=' + ReadPath(mgef, 'Magic Effect Data\DATA - Data\Delivery|Magic Effect Data\DATA\Delivery|DATA - Data\Delivery|DATA\Delivery')
    + ' script=' + ReadPath(mgef, 'VMAD\Scripts\Script\ScriptName|VMAD\Scripts\[0]\ScriptName'));

  spel := NewRecord('SPEL', 'UM_TrackerAbility', $E31);
  trackerSpell := spel;
  SetElementEditValues(spel, 'FULL', 'Unraveling Magic');
  if not Assigned(ElementByPath(spel, 'SPIT')) then Add(spel, 'SPIT', True);
  TrySetNative(spel, 'SPIT\Flags', 1); // Manual Cost Calc
  TrySetEdit(spel, 'SPIT\Base Cost', '0');
  TrySetEdit(spel, 'SPIT\Type', 'Ability');
  TrySetEdit(spel, 'SPIT\Cast Type', 'Constant Effect');
  TrySetEdit(spel, 'SPIT\Target Type|SPIT\Delivery', 'Self');
  effs := ElementByPath(spel, 'Effects');
  if not Assigned(effs) then effs := Add(spel, 'Effects', True);
  eff := ElementByIndex(effs, 0);
  if not Assigned(eff) then eff := ElementAssign(effs, HighInteger, nil, False);
  TrySetEdit(eff, 'EFID - Base Effect|EFID', IntToHex(GetLoadOrderFormID(mgef), 8));
  TrySetEdit(eff, 'EFIT - EFIT\Magnitude|EFIT\Magnitude', '0');
  TrySetEdit(eff, 'EFIT - EFIT\Area|EFIT\Area', '0');
  TrySetEdit(eff, 'EFIT - EFIT\Duration|EFIT\Duration', '0');
  AddMessage('  tracker ability: type=' + ReadPath(spel, 'SPIT\Type')
    + ' cast=' + ReadPath(spel, 'SPIT\Cast Type')
    + ' effect=' + ReadPath(eff, 'EFID - Base Effect|EFID'));
end;

// Adiciona um registro ao fim da FormList (cria a lista FormIDs se ainda não existir).
procedure AddToFormList(fl, rec: IInterface);
var
  lst, entry: IInterface;
begin
  lst := ElementByPath(fl, 'FormIDs');
  if not Assigned(lst) then begin
    lst := Add(fl, 'FormIDs', True);
    entry := ElementByIndex(lst, 0);
  end else
    entry := ElementAssign(lst, HighInteger, nil, False);
  SetEditValue(entry, IntToHex(GetLoadOrderFormID(rec), 8));
end;

// Primeiro modelo de MISC cujo nome contém "alembic" nos masters oficiais.
function FindAlembicModel: string;
var
  i, j: integer;
  f, g, r: IInterface;
begin
  Result := '';
  for i := 0 to FileCount - 1 do begin
    f := FileByIndex(i);
    if not IsOfficialMaster(GetFileName(f)) then Continue;
    g := GroupBySignature(f, 'MISC');
    if not Assigned(g) then Continue;
    for j := 0 to ElementCount(g) - 1 do begin
      r := ElementByIndex(g, j);
      if Pos('alembic', LowerCase(GetElementEditValues(r, 'FULL'))) > 0 then begin
        Result := GetElementEditValues(r, 'Model\MODL');
        if Result <> '' then Exit;
      end;
    end;
  end;
end;

// Passo 1 (addMasters = True): adiciona os masters necessários.
// Passo 2 (addMasters = False): coloca os alembics na FormList.
function ProcessAlembics(fl: IInterface; addMasters: boolean): integer;
var
  i, j: integer;
  f, g, r: IInterface;
begin
  Result := 0;
  for i := 0 to FileCount - 1 do begin
    f := FileByIndex(i);
    if not IsOfficialMaster(GetFileName(f)) then Continue;
    g := GroupBySignature(f, 'MISC');
    if not Assigned(g) then Continue;
    for j := 0 to ElementCount(g) - 1 do begin
      r := ElementByIndex(g, j);
      if not IsMaster(r) then Continue;
      if Pos('alembic', LowerCase(GetElementEditValues(r, 'FULL'))) = 0 then Continue;
      if addMasters then
        AddMasterIfMissing(plugin, GetFileName(f))
      else begin
        AddToFormList(fl, r);
        AddMessage('  alembic: ' + Name(r));
      end;
      Inc(Result);
    end;
  end;
end;

function SplitBar(s: string): TStringList;
begin
  Result := TStringList.Create;
  Result.Delimiter := '|';
  Result.StrictDelimiter := True;
  Result.DelimitedText := s;
end;

// Todos os registros (originais) dos masters oficiais com esse FULL (sem diferenciar maiúsculas).
procedure CollectByFullName(sig, fullName: string; fl: IInterface; var count: integer);
var
  i, j: integer;
  f, g, r: IInterface;
begin
  for i := 0 to FileCount - 1 do begin
    f := FileByIndex(i);
    if not IsOfficialMaster(GetFileName(f)) then Continue;
    g := GroupBySignature(f, sig);
    if not Assigned(g) then Continue;
    for j := 0 to ElementCount(g) - 1 do begin
      r := ElementByIndex(g, j);
      if not IsMaster(r) then Continue;
      if SameText(GetElementEditValues(r, 'FULL'), fullName) then begin
        AddToFormList(fl, r);
        AddMessage('  ' + fullName + ': ' + Name(r));
        Inc(count);
      end;
    end;
  end;
end;

// Magias do Spells.json: primeiro a magia ensinada por um tomo (a versão do jogador),
// senão um SPEL do tipo "Spell" com o mesmo nome. Sem nenhuma: entra a habilidade
// do acompanhante como marcador (o Papyrus ignora).
procedure BuildSpellList(placeholder: IInterface);
var
  names, found: TStringList;
  i, j, k, missing: integer;
  f, g, r, t, sp, fl: IInterface;
  nm, edid: string;
begin
  found := TStringList.Create;
  for i := 0 to FileCount - 1 do begin
    f := FileByIndex(i);
    if not IsOfficialMaster(GetFileName(f)) then Continue;
    g := GroupBySignature(f, 'BOOK');
    if not Assigned(g) then Continue;
    for j := 0 to ElementCount(g) - 1 do begin
      r := ElementByIndex(g, j);
      if not IsMaster(r) then Continue;
      t := ElementByPath(r, 'DATA\Teaches');
      if not Assigned(t) then t := ElementByPath(r, 'DATA\Spell');
      if not Assigned(t) then Continue;
      sp := LinksTo(t);
      if not Assigned(sp) then Continue;
      if Signature(sp) <> 'SPEL' then Continue;
      nm := GetElementEditValues(sp, 'FULL');
      if (nm <> '') and (found.IndexOf(nm) < 0) then found.AddObject(nm, sp);
    end;
  end;
  AddMessage('  spell tomes found: ' + IntToStr(found.Count));
  // reserva: SPEL do tipo Spell que não seja de NPC
  for i := 0 to FileCount - 1 do begin
    f := FileByIndex(i);
    if not IsOfficialMaster(GetFileName(f)) then Continue;
    g := GroupBySignature(f, 'SPEL');
    if not Assigned(g) then Continue;
    for j := 0 to ElementCount(g) - 1 do begin
      r := ElementByIndex(g, j);
      if not IsMaster(r) then Continue;
      nm := GetElementEditValues(r, 'FULL');
      if (nm = '') or (found.IndexOf(nm) >= 0) then Continue;
      if not SameText(GetElementEditValues(r, 'SPIT\Type'), 'Spell') then Continue;
      edid := LowerCase(EditorID(r));
      if (Pos('npc', edid) > 0) or (Pos('voice', edid) > 0) or (Pos('test', edid) > 0) then Continue;
      found.AddObject(nm, r);
    end;
  end;

  fl := NewRecord('FLST', 'UM_SpellList', $E40);
  names := SplitBar(SPELL_NAMES);
  missing := 0;
  for i := 0 to names.Count - 1 do begin
    k := found.IndexOf(names[i]);
    if k >= 0 then
      AddToFormList(fl, ObjectToElement(found.Objects[k]))
    else begin
      AddToFormList(fl, placeholder);
      AddMessage('  WARNING: spell not found: ' + names[i]);
      Inc(missing);
    end;
  end;
  AddMessage('  spell list: ' + IntToStr(names.Count - missing) + ' of ' + IntToStr(names.Count) + ' spells found');
  names.Free;
  found.Free;
end;

// Listas niveladas (pelo EditorID) que o Papyrus abastece com papel e tinta.
procedure BuildLeveledTargets(edids, flEdid: string; objId: integer);
var
  sl: TStringList;
  i, j, n: integer;
  f, g, r, fl: IInterface;
begin
  fl := NewRecord('FLST', flEdid, objId);
  sl := SplitBar(edids);
  n := 0;
  for i := 0 to sl.Count - 1 do
    for j := 0 to FileCount - 1 do begin
      f := FileByIndex(j);
      if not IsOfficialMaster(GetFileName(f)) then Continue;
      g := GroupBySignature(f, 'LVLI');
      if not Assigned(g) then Continue;
      r := MainRecordByEditorID(g, sl[i]);
      if Assigned(r) then begin
        AddToFormList(fl, r);
        Inc(n);
        Break;
      end;
    end;
  AddMessage('  ' + flEdid + ': ' + IntToStr(n) + ' of ' + IntToStr(sl.Count) + ' leveled lists');
  sl.Free;
end;

procedure BuildBurnout;
var
  mgef, spel, effs, eff: IInterface;
begin
  mgef := NewRecord('MGEF', 'UM_BurnoutEffect', $E50);
  SetElementEditValues(mgef, 'FULL', 'Arcane Burnout');
  if not Assigned(ElementByPath(mgef, 'Magic Effect Data')) then Add(mgef, 'Magic Effect Data', True);
  if not Assigned(ElementByPath(mgef, 'Magic Effect Data\DATA - Data')) and not Assigned(ElementByPath(mgef, 'DATA - Data')) then
    Add(mgef, 'DATA', True);
  // Detrimental | No Duration | No Magnitude | No Area | No Death Dispel
  TrySetNative(mgef, 'Magic Effect Data\DATA - Data\Flags|Magic Effect Data\DATA\Flags|DATA - Data\Flags|DATA\Flags', $10000E04);
  TrySetEdit(mgef, 'Magic Effect Data\DATA - Data\Archtype|Magic Effect Data\DATA\Archtype|DATA - Data\Archtype|DATA\Archtype|Magic Effect Data\DATA - Data\Archetype|DATA\Archetype', 'Script');
  TrySetEdit(mgef, 'Magic Effect Data\DATA - Data\Casting Type|Magic Effect Data\DATA\Casting Type|DATA - Data\Casting Type|DATA\Casting Type', 'Constant Effect');
  TrySetEdit(mgef, 'Magic Effect Data\DATA - Data\Delivery|Magic Effect Data\DATA\Delivery|DATA - Data\Delivery|DATA\Delivery', 'Self');
  TrySetEdit(mgef, 'Magic Effect Data\DATA - Data\Magic Skill|Magic Effect Data\DATA\Magic Skill|DATA - Data\Magic Skill|DATA\Magic Skill', 'None');
  TrySetEdit(mgef, 'Magic Effect Data\DATA - Data\Resist Value|Magic Effect Data\DATA\Resist Value|DATA - Data\Resist Value|DATA\Resist Value', 'None');
  if not Assigned(ElementByPath(mgef, 'DNAM')) then Add(mgef, 'DNAM', True);
  SetElementEditValues(mgef, 'DNAM', 'Too much study has overtaxed your mind. Cure Disease or reaching a new level clears your burnout.');
  AttachScripts(mgef, 'UM_BurnoutEffect');

  spel := NewRecord('SPEL', 'UM_BurnoutDisease', $E51);
  SetElementEditValues(spel, 'FULL', 'Arcane Burnout');
  if not Assigned(ElementByPath(spel, 'SPIT')) then Add(spel, 'SPIT', True);
  TrySetNative(spel, 'SPIT\Flags', 1);
  TrySetEdit(spel, 'SPIT\Base Cost', '0');
  TrySetEdit(spel, 'SPIT\Type', 'Disease');
  TrySetEdit(spel, 'SPIT\Cast Type', 'Constant Effect');
  TrySetEdit(spel, 'SPIT\Target Type|SPIT\Delivery', 'Self');
  effs := ElementByPath(spel, 'Effects');
  if not Assigned(effs) then effs := Add(spel, 'Effects', True);
  eff := ElementByIndex(effs, 0);
  if not Assigned(eff) then eff := ElementAssign(effs, HighInteger, nil, False);
  TrySetEdit(eff, 'EFID - Base Effect|EFID', IntToHex(GetLoadOrderFormID(mgef), 8));
  TrySetEdit(eff, 'EFIT - EFIT\Magnitude|EFIT\Magnitude', '0');
  TrySetEdit(eff, 'EFIT - EFIT\Area|EFIT\Area', '0');
  TrySetEdit(eff, 'EFIT - EFIT\Duration|EFIT\Duration', '0');
  AddMessage('  burnout disease: type=' + ReadPath(spel, 'SPIT\Type') + ' effect=' + ReadPath(eff, 'EFID - Base Effect|EFID'));
end;

// Modelo de livro "antigo" para o Cryptic Book (o do Burned Book, se nada melhor aparecer).
function FindCrypticModel(skyrim: IInterface): string;
var
  g, r: IInterface;
  i: integer;
  m: string;
begin
  Result := '';
  // reserva: o modelo do Burned Book (um MISC)
  g := GroupBySignature(skyrim, 'MISC');
  if Assigned(g) then
    for i := 0 to ElementCount(g) - 1 do begin
      r := ElementByIndex(g, i);
      if SameText(EditorID(r), 'BurnedBook01') then begin
        Result := GetElementEditValues(r, 'Model\MODL');
        Break;
      end;
    end;
  g := GroupBySignature(skyrim, 'BOOK');
  if not Assigned(g) then Exit;
  for i := 0 to ElementCount(g) - 1 do begin
    r := ElementByIndex(g, i);
    m := GetElementEditValues(r, 'Model\MODL');
    if m = '' then Continue;
    if Pos('ancient', LowerCase(m)) > 0 then begin
      Result := m;
      Exit;
    end;
  end;
end;

// ---- loot ----------------------------------------------------------------

// Lista nivelada nova. flags: 1 = todos os níveis, 2 = cada item da contagem, 4 = Use All.
function NewLeveled(edid: string; objId, chanceNone, flags: integer): IInterface;
begin
  Result := NewRecord('LVLI', edid, objId);
  if not Assigned(ElementByPath(Result, 'LVLD')) then Add(Result, 'LVLD', True);
  TrySetNative(Result, 'LVLD|LVLD - Chance None', chanceNone);
  if not Assigned(ElementByPath(Result, 'LVLF')) then Add(Result, 'LVLF', True);
  TrySetNative(Result, 'LVLF|LVLF - Flags', flags);
end;

procedure AddLeveledEntry(lv, rec: IInterface; cnt: integer);
var
  ents, e, llct: IInterface;
begin
  ents := ElementByPath(lv, 'Leveled List Entries');
  e := nil;
  if not Assigned(ents) then begin
    ents := Add(lv, 'Leveled List Entries', True);
    e := ElementByIndex(ents, 0);
  end;
  if not Assigned(e) then e := ElementAssign(ents, HighInteger, nil, False);
  TrySetEdit(e, 'LVLO\Reference|LVLO - Base Data\Reference', IntToHex(GetLoadOrderFormID(rec), 8));
  TrySetEdit(e, 'LVLO\Level|LVLO - Base Data\Level', '1');
  TrySetEdit(e, 'LVLO\Count|LVLO - Base Data\Count', IntToStr(cnt));
  llct := ElementByPath(lv, 'LLCT');
  if Assigned(llct) then SetEditValue(llct, IntToStr(ElementCount(ents)));
end;

// Cryptic Book e Burned Book em baús de chefe, baús comuns, barris e sacos (cada um com a sua chance).
procedure BuildLoot(skyrim, cryptic: IInterface);
var
  burned, cBoss, bBoss, cChest, bChest, bBarrel, boss, chest: IInterface;
begin
  burned := FindByFullName(skyrim, 'MISC', 'Burned Book');
  if not Assigned(burned) then begin
    AddMessage('  WARNING: no Burned Book MISC in Skyrim.esm; loot lists not built');
    Exit;
  end;
  cBoss := NewLeveled('UM_LootCrypticBoss', $E62, 90, 0);
  AddLeveledEntry(cBoss, cryptic, 1);
  bBoss := NewLeveled('UM_LootBurnedBoss', $E63, 80, 0);
  AddLeveledEntry(bBoss, burned, 1);
  cChest := NewLeveled('UM_LootCrypticChest', $E64, 98, 0);
  AddLeveledEntry(cChest, cryptic, 1);
  bChest := NewLeveled('UM_LootBurnedChest', $E65, 94, 0);
  AddLeveledEntry(bChest, burned, 1);
  bBarrel := NewLeveled('UM_LootBurnedBarrel', $E66, 98, 0);
  AddLeveledEntry(bBarrel, burned, 1);

  boss := NewLeveled('UM_LootBoss', $E60, 0, 4);
  AddLeveledEntry(boss, cBoss, 1);
  AddLeveledEntry(boss, bBoss, 1);
  chest := NewLeveled('UM_LootChest', $E61, 0, 4);
  AddLeveledEntry(chest, cChest, 1);
  AddLeveledEntry(chest, bChest, 1);
  AddMessage('  loot lists: UM_LootBoss flags=' + ReadPath(boss, 'LVLF|LVLF - Flags')
    + ' entries=' + IntToStr(ElementCount(ElementByPath(boss, 'Leveled List Entries')))
    + ', UM_LootCrypticBoss chance none=' + ReadPath(cBoss, 'LVLD|LVLD - Chance None'));

  // os containers recebem estas listas pela DLL (SKSE\Plugins\UnravelingMagic\Containers\UnravelingMagic.ini)
end;

procedure BuildMagic(skyrim, placeholder: IInterface);
var
  fl, cryptic: IInterface;
  n: integer;
begin
  BuildSpellList(placeholder);

  fl := NewRecord('FLST', 'UM_PaperList', $E41);
  n := 0;
  CollectByFullName('MISC', 'Roll of Paper', fl, n);
  if n = 0 then AddMessage('  WARNING: no "Roll of Paper" found');
  fl := NewRecord('FLST', 'UM_InkList', $E42);
  n := 0;
  CollectByFullName('MISC', 'Inkwell', fl, n);
  if n = 0 then AddMessage('  WARNING: no "Inkwell" found');
  fl := NewRecord('FLST', 'UM_BurnedBookList', $E43);
  n := 0;
  // no Skyrim.esm o Burned Book é um MISC (BurnedBook01); BOOK fica por garantia
  CollectByFullName('MISC', 'Burned Book', fl, n);
  CollectByFullName('BOOK', 'Burned Book', fl, n);
  if n = 0 then AddMessage('  WARNING: no "Burned Book" found');

  cryptic := NewMisc('UM_CrypticBook', 'Cryptic Book', FindCrypticModel(skyrim), 20, $E44);
  SetElementEditValues(cryptic, 'DATA\Weight', '1');

  BuildLeveledTargets(VENDOR_LVLI, 'UM_VendorLists', $E45);
  BuildLeveledTargets(LOOT_LVLI, 'UM_LootLists', $E46);
  BuildBurnout;
  BuildLoot(skyrim, cryptic);
end;

function Initialize: integer;
var
  skyrim, fl, q, alembic: IInterface;
  essNames, essModels: TStringList;
  i, n: integer;
  model: string;
begin
  Result := 0;

  if Assigned(FindFile(PLUGIN_NAME)) then begin
    AddMessage('[Unraveling Magic] ' + PLUGIN_NAME + ' is already loaded. Delete it (or remove it from the load) to rebuild.');
    Result := 1;
    Exit;
  end;
  skyrim := FindFile('Skyrim.esm');
  if not Assigned(skyrim) then begin
    AddMessage('[Unraveling Magic] Skyrim.esm must be loaded.');
    Result := 1;
    Exit;
  end;

  plugin := AddNewFileName(PLUGIN_NAME, True);
  if not Assigned(plugin) then begin
    AddMessage('[Unraveling Magic] Could not create ' + PLUGIN_NAME);
    Result := 1;
    Exit;
  end;
  AddMasterIfMissing(plugin, 'Skyrim.esm');
  // todos os masters oficiais carregados (as magias e listas podem vir das DLCs)
  for i := 0 to FileCount - 1 do
    if IsOfficialMaster(GetFileName(FileByIndex(i))) then AddMasterIfMissing(plugin, GetFileName(FileByIndex(i)));
  ProcessAlembics(nil, True);

  // ---- Research Journal
  NewMisc('UM_ResearchJournal', 'Research Journal', FindJournalModel(skyrim), 150, $E00);

  // ---- Essências (ordem = Config.json). Modelo emprestado de um ingrediente vanilla.
  essNames := TStringList.Create;
  essModels := TStringList.Create;
  essNames.CommaText := 'Frost,Fire,Lightning,Life,Death,Mind,Balance,Energy,Time,Dimension';
  essModels.Delimiter := ',';
  essModels.StrictDelimiter := True;
  essModels.DelimitedText := 'Frost Salts,Fire Salts,Void Salts,Glowing Mushroom,Bone Meal,Moon Sugar,Salt Pile,Glow Dust,Nirnroot,Ectoplasm';
  for i := 0 to essNames.Count - 1 do begin
    model := ModelOfIngredient(skyrim, essModels[i]);
    NewMisc('UM_Essence' + essNames[i], 'Essence of ' + essNames[i], model, 10, $E01 + i);
  end;
  essNames.Free;
  essModels.Free;

  // ---- Alembic próprio do mod (o jogo base só tem o Tolfdir's Alembic, que é item de quest)
  alembic := NewMisc('UM_Alembic', 'Alembic', FindAlembicModel, 75, $E11);
  SetElementEditValues(alembic, 'DATA\Weight', '2');

  // ---- Lista de alembics que liberam a aba ALCHEMY
  fl := NewRecord('FLST', 'UM_AlembicList', $E10);
  AddToFormList(fl, alembic);
  n := ProcessAlembics(fl, False) + 1;

  // ---- Quest principal
  q := NewRecord('QUST', 'UM_MainQuest', $E20);
  SetElementEditValues(q, 'FULL', 'Unraveling Magic');
  Add(q, 'DNAM', True);
  SetElementNativeValues(q, 'DNAM\Flags', 1); // Start Game Enabled
  AttachScripts(q, 'UM_Main,UM_Registry,UM_Alchemy,UM_Magic,UM_MCM'); // UM_MCM: pagina do MCM (SkyUI)

  // ---- acompanhante de inventário
  BuildTracker;

  // ---- aba MAGIC
  BuildMagic(skyrim, trackerSpell);

  AddMessage('[Unraveling Magic] ' + PLUGIN_NAME + ' built: journal, 10 essences, Alembic item, ' + IntToStr(n) + ' alembics in list, main quest, inventory tracker, MAGIC records.');
  AddMessage('[Unraveling Magic] Check UM_MainQuest > VMAD > Scripts, then close xEdit and SAVE.');
end;

end.
