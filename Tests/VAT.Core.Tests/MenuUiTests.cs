using System;
using System.Linq;
using VAT.Core.UI;
using VAT.Core.World;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class MenuUiTests
    {
        [Fact]
        public void MainMenuIsOrderedAndOnlyOffersEpilogueAfterCampaign()
        {
            var flow = new MenuFlowController();
            Assert.Equal(MenuScreen.Title, flow.Current);
            Assert.False(flow.Back());
            Assert.False(flow.Choose(MainMenuOption.Story));
            flow.Go(MenuScreen.MainMenu);
            Assert.Equal(new[] { MainMenuOption.Story, MainMenuOption.Duel, MainMenuOption.Training,
                MainMenuOption.Characters, MainMenuOption.Controls, MainMenuOption.Options }, flow.MainOptions);
            Assert.False(flow.Choose(MainMenuOption.Epilogue));
            flow.CampaignCompleted = true;
            Assert.Equal(MainMenuOption.Epilogue, flow.MainOptions.Last());
            Assert.True(flow.Choose(MainMenuOption.Epilogue));
            Assert.Equal(MenuScreen.Epilogue, flow.Current);
            Assert.True(flow.Back());
            Assert.Equal(MenuScreen.MainMenu, flow.Current);
            Assert.Throws<ArgumentOutOfRangeException>(() => flow.Go((MenuScreen)(-1)));
        }

        [Fact]
        public void ReturningToMainMenuFromGameplayOrDefeatRestoresOnlyTitle()
        {
            var flow = new MenuFlowController();
            foreach (var screen in new[] { MenuScreen.Pause, MenuScreen.GameOver })
            {
                flow.Reset(MenuScreen.Gameplay);
                flow.Lend(screen);

                flow.ReturnToMainMenu();

                Assert.Equal(MenuScreen.MainMenu, flow.Current);
                Assert.False(flow.IsLent);
                Assert.True(flow.Back());
                Assert.Equal(MenuScreen.Title, flow.Current);
                Assert.False(flow.Back());
            }
        }

        [Fact]
        public void NestedLoansRestoreTheirReturnTargetsWithoutLeakingHistory()
        {
            var flow = new MenuFlowController();
            flow.Reset(MenuScreen.Gameplay);
            Assert.True(flow.RequiresPointerLock);
            flow.Go(MenuScreen.Pause);
            flow.Lend(MenuScreen.Camp);
            flow.Go(MenuScreen.Options);
            flow.Lend(MenuScreen.CharacterSheet);
            Assert.False(flow.RequiresPointerLock);
            Assert.True(flow.Back());
            Assert.Equal(MenuScreen.Options, flow.Current);
            Assert.True(flow.ReturnFromLend());
            Assert.Equal(MenuScreen.Pause, flow.Current);
            Assert.False(flow.IsLent);
            Assert.False(flow.ReturnFromLend());
            Assert.True(flow.Back());
            Assert.True(flow.RequiresPointerLock);
            foreach (MenuScreen screen in Enum.GetValues(typeof(MenuScreen)))
            {
                flow.Reset(screen);
                Assert.Equal(screen == MenuScreen.Gameplay, flow.RequiresPointerLock);
            }
        }

        [Fact]
        public void SelectionUsesModeSpecificPartyOpponentAndStageRules()
        {
            var flow = new MenuFlowController();
            flow.Go(MenuScreen.MainMenu);
            Assert.True(flow.Choose(MainMenuOption.Duel));
            Assert.Equal(MenuScreen.CharacterSelect, flow.Current);
            var selection = flow.Selection;
            Assert.Equal("cronos", selection.Foe);
            Assert.True(selection.TrySetFoe("omega", "bunker"));
            Assert.True(selection.TrySetStage("ruinas"));
            Assert.False(selection.TrySetStage(""));
            Assert.Equal("ruinas", selection.Stage);
            string gesture = null;
            selection.PickGesture += id => gesture = id;
            Assert.False(selection.FocusHero("cronos"));
            Assert.True(selection.FocusHero("thomas"));
            Assert.Equal("thomas", gesture);
            Assert.Equal(new[] { "shinkai" }, selection.Team);
            Assert.True(selection.ToggleHero("thomas"));
            Assert.False(selection.ToggleHero("thomas"));
            Assert.Equal(new[] { "thomas" }, selection.Team);

            selection.Begin(BattleMode.Story, "omega", "bunker", "prologo-a");
            Assert.Equal("prologo-a", selection.ChapterId);
            Assert.True(selection.ToggleHero("mikhail"));
            Assert.True(selection.ToggleHero("thomas"));
            Assert.False(selection.TrySetFoe("cronos", "patio"));
            Assert.False(selection.TrySetStage("patio"));
            Assert.Equal(new[] { "shinkai", "mikhail", "thomas" }, selection.Team);
            Assert.True(selection.ToggleHero("mikhail"));
            Assert.Equal(new[] { "shinkai", "thomas" }, selection.Team);

            Assert.True(flow.Back());
            Assert.True(flow.Choose(MainMenuOption.Training));
            Assert.Equal("dummy", selection.Foe);
            Assert.Equal(1, selection.TeamLimit);
            Assert.False(selection.CanPickFoeAndStage);
            Assert.Throws<ArgumentException>(() => selection.Begin(BattleMode.Duel, null, ""));
        }

        [Fact]
        public void FixedStoryTrioAllowsFocusingAStarterButCannotDropHeroes()
        {
            var selection = new CharacterSelection();
            selection.Begin(BattleMode.Story, "omega", "bunker", "prologo-a", fixedTrio: true);
            Assert.True(selection.HasFixedTrio);
            Assert.Equal(new[] { "shinkai", "thomas", "mikhail" }, selection.Team);
            Assert.True(selection.FocusHero("mikhail"));
            Assert.Equal("mikhail", selection.HeroInFocus);
            Assert.False(selection.ToggleHero("shinkai"));
            Assert.False(selection.ToggleHero("omega"));
            Assert.Equal("mikhail", selection.HeroInFocus);
            Assert.Equal(3, selection.Team.Count);

            Assert.Throws<ArgumentException>(() => selection.Begin(BattleMode.Duel, "omega", "bunker", fixedTrio: true));
            selection.Begin(BattleMode.Duel, "omega", "bunker");
            Assert.False(selection.HasFixedTrio);
            Assert.True(selection.ToggleHero("mikhail"));
            Assert.Equal(new[] { "mikhail" }, selection.Team);
        }

        [Fact]
        public void SheetFocusDoesNotEquipAndInwardReturnsToTheSameTab()
        {
            var sheet = new CharacterSheetModel(new MenuInventory());
            sheet.SelectTab(SheetTab.Weapon);
            Assert.Equal(SheetPose.ShowWeapon, sheet.Pose);
            Assert.True(sheet.OpenChoices(GearSlot.Weapon));
            Assert.False(sheet.FocusItem("kazerehai"));
            Assert.True(sheet.FocusItem("celeste"));
            Assert.Equal("celeste", sheet.PreviewItemId);
            Assert.Equal("denkirehai", sheet.Equipped(GearSlot.Weapon));
            Assert.True(sheet.Inward());
            Assert.Equal(SheetTab.Weapon, sheet.Tab);
            Assert.Null(sheet.OpenSlot);
            Assert.Null(sheet.PreviewItemId);
            Assert.False(sheet.Inward());
            Assert.False(sheet.ConfirmEquip());
            Assert.True(sheet.OpenChoices(GearSlot.Weapon));
            Assert.True(sheet.FocusItem("celeste"));
            Assert.True(sheet.ConfirmEquip());
            Assert.Equal("celeste", sheet.Equipped(GearSlot.Weapon));
        }

        [Fact]
        public void SheetHasIndependentLoadoutsAndNoDuplicateTechniqueOrAccessory()
        {
            var sheet = new CharacterSheetModel(new MenuInventory());
            sheet.SelectTab(SheetTab.Techniques);
            Assert.Equal(4, sheet.Slots.Count);
            sheet.OpenChoices(GearSlot.Technique1);
            sheet.FocusItem("indra");
            Assert.True(sheet.ConfirmEquip());
            Assert.Equal("indra", sheet.Equipped(GearSlot.Technique1));
            Assert.Equal("raijin", sheet.Equipped(GearSlot.Technique2));
            Assert.Equal("canhao-raios", sheet.Equipped(GearSlot.Ultimate));

            sheet.SelectTab(SheetTab.Accessories);
            Assert.Equal(3, sheet.Slots.Count);
            Assert.Null(sheet.Equipped(GearSlot.Accessory1));
            sheet.OpenChoices(GearSlot.Accessory2);
            Assert.True(sheet.FocusItem("amuleto"));
            Assert.True(sheet.ConfirmEquip());
            sheet.OpenChoices(GearSlot.Accessory1);
            sheet.FocusItem("amuleto");
            Assert.True(sheet.ConfirmEquip());
            Assert.Null(sheet.Equipped(GearSlot.Accessory2));
            Assert.Equal("amuleto", sheet.Equipped(GearSlot.Accessory1));

            Assert.True(sheet.SelectHero("mikhail"));
            Assert.Equal("#76D5CC", sheet.Hero.GalaxyAccent);
            Assert.Null(sheet.Equipped(GearSlot.Accessory1));
            sheet.SelectTab(SheetTab.Outfits);
            Assert.True(sheet.OpenChoices(GearSlot.Outfit));
            Assert.False(sheet.FocusItem("manto-trovao"));
            Assert.True(sheet.FocusItem("manto-neblina"));
            Assert.True(sheet.ConfirmEquip());
            Assert.Equal("manto-neblina", sheet.Equipped(GearSlot.Outfit));
        }

        [Fact]
        public void SheetOnlySpendsAtCampfireAndEnforcesSkillPrerequisites()
        {
            var inventory = new MenuInventory();
            inventory.Earn(100, 2);
            var sheet = new CharacterSheetModel(inventory);
            foreach (var access in new[] { SheetAccess.Armory, SheetAccess.PreBattle, SheetAccess.PauseViewOnly })
            {
                sheet.Open(access);
                Assert.False(sheet.CanSpend);
                Assert.NotEmpty(sheet.Skills);
                Assert.Equal(1, sheet.Level);
                Assert.False(sheet.TryLevelUp());
                Assert.False(sheet.TryUnlockSkill("dragao"));
            }
            Assert.False(sheet.CanEquip);
            sheet.SelectTab(SheetTab.Weapon);
            sheet.OpenChoices(GearSlot.Weapon);
            Assert.True(sheet.FocusItem("celeste"));
            Assert.False(sheet.ConfirmEquip());

            sheet.Open(SheetAccess.Campfire);
            sheet.SelectTab(SheetTab.Techniques);
            sheet.OpenChoices(GearSlot.Technique1);
            Assert.True(sheet.FocusItem("dragao"));
            Assert.False(sheet.ConfirmEquip());
            Assert.False(sheet.TryUnlockSkill("kai"));
            Assert.False(sheet.TryUnlockSkill("unknown"));
            Assert.True(sheet.TryUnlockSkill("dragao"));
            Assert.True(sheet.ConfirmEquip());
            Assert.False(sheet.TryUnlockSkill("dragao"));
            Assert.True(sheet.TryUnlockSkill("kai"));
            Assert.True(sheet.TryLevelUp());
            Assert.Equal(0, inventory.Points);
            Assert.Equal(2, sheet.Level);
            Assert.Equal(110, sheet.Vitality);
            Assert.False(sheet.TryLevelUp());
            Assert.Equal(0, inventory.Souls);
        }

        [Fact]
        public void PreBattleSheetRestrictsHeroTabsAndRejectsInvalidTeams()
        {
            var sheet = new CharacterSheetModel(new MenuInventory());
            sheet.Open(SheetAccess.PreBattle, new[] { "thomas", "mikhail", "thomas" }, "mikhail");
            Assert.Equal(new[] { "thomas", "mikhail" }, sheet.VisibleHeroes);
            Assert.Equal("mikhail", sheet.Hero.Id);
            Assert.False(sheet.SelectHero("shinkai"));
            Assert.False(sheet.OpenChoices(GearSlot.Weapon));
            Assert.Empty(sheet.Choices);
            Assert.Throws<ArgumentException>(() => sheet.Open(SheetAccess.PreBattle, Array.Empty<string>()));
            Assert.Throws<ArgumentException>(() => sheet.Open(SheetAccess.PreBattle, new[] { "omega" }));
        }

        [Fact]
        public void SmithyCraftsMissingWeaponsAndUpgradesInOrderWithAtomicCosts()
        {
            var world = new OpenWorldState();
            var inv = new MenuInventory();
            var camp = new CampAndSmithyModel(world, inv);
            Assert.False(camp.ShowsTabs);
            Assert.Empty(camp.Grid);
            camp.OpenStandalone(CampAccess.Anvil, CampTab.Smithy);
            Assert.False(camp.ShowsTabs);
            Assert.Null(camp.Inspect("steel", 0));
            Assert.Null(camp.Inspect("geada", 6));
            Assert.Equal(6, camp.Grid.Count(cell => cell.Item.Id == "geada"));
            inv.Earn(3200, 0);
            inv.AddMaterial("steel", 42);
            Assert.Equal(SmithyAvailability.CannotAfford, camp.Inspect("geada", 0).Availability);
            Assert.False(camp.TryMake("geada", 0));
            Assert.Equal(3200, inv.Souls);
            Assert.Equal(42, inv.MaterialCount("steel"));
            inv.AddMaterial("frost", 7);
            inv.AddMaterial("bone", 3);
            inv.AddMaterial("horn", 3);
            inv.AddMaterial("amber", 3);
            Assert.False(camp.TryMake("geada", 1));
            for (int grade = 0; grade <= CampAndSmithyModel.MaxGrade; grade++)
            {
                Assert.True(camp.TryMake("geada", grade));
                Assert.Equal(grade, inv.WeaponGrade("geada"));
                Assert.False(camp.TryMake("geada", grade));
            }
            Assert.Equal(0, inv.MaterialCount("steel"));
            Assert.Equal(260, inv.Souls);
            Assert.False(camp.TryMake("geada", 6));
            var sheet = new CharacterSheetModel(inv);
            sheet.Open(SheetAccess.Campfire);
            sheet.SelectTab(SheetTab.Weapon);
            sheet.OpenChoices(GearSlot.Weapon);
            sheet.FocusItem("geada");
            Assert.True(sheet.ConfirmEquip());
        }

        [Fact]
        public void ConsumablesRequireCampfireRecipeAndSpace()
        {
            var state = new OpenWorldState();
            var inv = new MenuInventory();
            var camp = new CampAndSmithyModel(state, inv);
            Assert.False(camp.OpenCampfire("", false));
            Assert.True(camp.OpenCampfire("vale", false));
            Assert.True(camp.ShowsTabs);
            Assert.Equal(CampTab.Bonfire, camp.Tab);
            Assert.True(camp.SelectTab(CampTab.Smithy));
            Assert.Equal(SmithyAvailability.WrongLocation, camp.Inspect("denkirehai", 1).Availability);
            Assert.True(camp.SelectCategory(SmithyCategory.Consumables));
            Assert.Equal(SmithyAvailability.RecipeUnknown, camp.Inspect("frasco", 0).Availability);
            Assert.True(inv.LearnRecipe("frasco"));
            Assert.False(inv.LearnRecipe("steel"));
            Assert.Equal(SmithyAvailability.CannotAfford, camp.Inspect("frasco", 0).Availability);
            inv.AddMaterial("frost", 4);
            Assert.False(camp.TryMake("denkirehai", 1));
            Assert.False(camp.TryMake("frasco", 1));
            Assert.True(camp.TryMake("frasco", 0));
            Assert.True(camp.TryMake("frasco", 1));
            Assert.Equal(SmithyAvailability.BagFull, camp.Inspect("frasco", 2).Availability);
            inv.ExpandBag();
            Assert.True(camp.TryMake("frasco", 2));
            Assert.Equal(3, inv.ConsumableCount("frasco"));
            camp.OpenStandalone(CampAccess.Pause, CampTab.Smithy);
            Assert.False(camp.SelectTab(CampTab.Map));
            Assert.True(camp.SelectCategory(SmithyCategory.Consumables));
            Assert.Equal(SmithyAvailability.WrongLocation, camp.Inspect("frasco", 3).Availability);
        }

        [Fact]
        public void FastTravelOnlyUsesDiscoveredCampfiresWhileSafe()
        {
            var world = new OpenWorldState();
            var camp = new CampAndSmithyModel(world, new MenuInventory());
            Assert.True(world.TryRestAtCamp("vale"));
            Assert.True(camp.OpenCampfire("montanha", true));
            Assert.False(camp.TryFastTravel("vale"));
            Assert.True(camp.SelectTab(CampTab.Map));
            Assert.False(camp.TryFastTravel("desconhecido"));
            Assert.False(camp.TryFastTravel(null));
            world.SetInCombat(true);
            Assert.False(camp.TryFastTravel("vale"));
            world.SetInCombat(false);
            world.SetDeepWater(true);
            Assert.False(camp.TryFastTravel("vale"));
            world.SetDeepWater(false);
            Assert.True(camp.TryFastTravel("vale"));
            Assert.Equal("vale", world.LastCampId);
            camp.OpenStandalone(CampAccess.Pause, CampTab.Map);
            Assert.False(camp.TryFastTravel("montanha"));
        }

        [Fact]
        public void LoadingReusesTheScreenAndShowsBootDiagnosticsOnlyOnFailure()
        {
            var model = new LoadingScreenModel(new[] { ("Primeira", "1"), ("Segunda", "2") });
            Assert.False(model.Step(.3));
            Assert.False(model.Fail("falha"));
            var snapshot = new PartyStatusSnapshot(1, 2, 3, 4, 5);
            model.Open(LoadingKind.Boot, snapshot);
            Assert.Equal(2, model.Party.FlaskCapacity);
            Assert.Equal(5, model.Party.Souls);
            Assert.Equal("Primeira", model.Tip.Value.Title);
            Assert.True(model.NextTip());
            Assert.Equal("Segunda", model.Tip.Value.Title);
            Assert.True(model.NextTip());
            Assert.Equal("Primeira", model.Tip.Value.Title);
            Assert.True(model.Step(.45, "Modelos"));
            Assert.False(model.Step(.25));
            Assert.Empty(model.VisibleBootLog);
            Assert.True(model.Fail("Cena ausente"));
            Assert.Equal(new[] { "Modelos", "Cena ausente" }, model.VisibleBootLog);
            Assert.False(model.Step(1));
            model.Close();
            Assert.Empty(model.VisibleBootLog);
            model.Open(LoadingKind.Battle, snapshot);
            Assert.Equal(0, model.Progress);
            Assert.True(model.Fail("Arena ausente"));
            Assert.Empty(model.VisibleBootLog);
            Assert.Equal("Arena ausente", model.Stage);
            Assert.Throws<ArgumentOutOfRangeException>(() => model.Step(double.NaN));
        }

        [Fact]
        public void LoadingAllowsNoTipsAndCompletesCleanly()
        {
            var empty = new LoadingScreenModel(Array.Empty<(string, string)>());
            empty.Open(LoadingKind.Battle);
            Assert.Null(empty.Tip);
            Assert.Null(empty.Party);
            Assert.False(empty.NextTip());
            Assert.True(empty.Step(.8));
            empty.Close();
            Assert.False(empty.IsOpen);
            Assert.Equal(1, empty.Progress);
            Assert.Throws<ArgumentException>(() => new PartyStatusSnapshot(2, 1, 1, 0, 0));
        }

        [Fact]
        public void DefeatRejectsVictoryAndWrapsSelectionThroughAvailableActions()
        {
            var model = new GameOverModel();
            Assert.False(model.Open(true, "mikhail", "Ômega", true, true));
            Assert.False(model.Open(false, "omega", "Ômega"));
            Assert.Empty(model.Options);
            Assert.Null(model.Selected);
            Assert.False(model.Move(1));
            Assert.True(model.Open(false, "mikhail", "Ômega", true, true));
            Assert.Equal("ko_mikhail", model.PortraitKey);
            Assert.Equal("Ômega", model.Opponent);
            Assert.Equal(new[] { DefeatAction.Retry, DefeatAction.RetryPhase, DefeatAction.ReturnToCamp, DefeatAction.MainMenu }, model.Options);
            Assert.Equal(DefeatAction.Retry, model.Selected);
            Assert.True(model.Move(-1));
            Assert.Equal(DefeatAction.MainMenu, model.Selected);
            Assert.True(model.Move(1));
            Assert.Equal(DefeatAction.Retry, model.Selected);
            Assert.False(model.Select(4));
            Assert.True(model.Open(false, "shinkai", null));
            Assert.Equal(new[] { DefeatAction.Retry, DefeatAction.MainMenu }, model.Options);
            model.Close();
            Assert.Null(model.PortraitKey);
            Assert.False(model.IsOpen);
        }

        [Fact]
        public void AllItemStencilsAreDistinctAndInvertedWithoutIntermediateValues()
        {
            var registry = StencilIconRegistry.CreateDefault();
            Assert.True(registry.Covers(MenuCatalog.Items));
            Assert.Equal(MenuCatalog.Items.Count, registry.Count);
            Assert.Equal(Enum.GetValues(typeof(ItemKind)).Length, MenuCatalog.Items.Select(item => item.Kind).Distinct().Count());
            foreach (var item in MenuCatalog.Items)
            {
                var stencil = registry.Find(item.IconKey);
                Assert.NotNull(stencil);
                Assert.Contains(stencil.Rows, row => row != 0);
                for (int y = 0; y < StencilIcon.Size; y++)
                for (int x = 0; x < StencilIcon.Size; x++)
                    Assert.NotEqual(stencil.IsBlack(x, y), stencil.IsBlack(x, y, selected: true));
            }
            Assert.Null(registry.Find("desconhecido"));
            Assert.Null(registry.Find(null));
            var existing = registry.Find("denkirehai");
            Assert.Throws<ArgumentException>(() => new StencilIconRegistry(new[] { existing, existing }));
            Assert.Throws<ArgumentException>(() => new StencilIconRegistry(new[] { existing, new StencilIcon("copia", existing.Rows) }));
            Assert.Throws<ArgumentException>(() => new StencilIcon("vazio", new uint[32]));
            Assert.Throws<ArgumentOutOfRangeException>(() => existing.IsBlack(-1, 0));
            Assert.Equal(0, new StencilIconRegistry(Array.Empty<StencilIcon>()).Count);
        }
    }
}
