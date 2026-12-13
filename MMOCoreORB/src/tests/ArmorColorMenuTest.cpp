// The free "Color Change" menu: which variable it offers (ArmorObjectMenuComponent::getColorVariable).
#include "gtest/gtest.h"
#include "server/zone/objects/tangible/components/ArmorObjectMenuComponent.h"
#include "templates/customization/BasicRangedIntCustomizationVariable.h"
#include "templates/params/PaletteColorCustomizationVariable.h"

namespace {
typedef VectorMap<String, Reference<CustomizationVariable*> > Variables;

void addColor(Variables& variables, const char* name) {
	variables.put(name, new PaletteColorCustomizationVariable(0, "palette/wr_metal.pal"));
}

void addBlend(Variables& variables, const char* name) {
	variables.put(name, new BasicRangedIntCustomizationVariable(0, 256, 0));
}
}

TEST(ArmorColorMenuTest, SecondPaletteColourWins) {
	Variables variables;
	addColor(variables, "/private/index_color_0");
	addColor(variables, "/private/index_color_1");
	addColor(variables, "/private/index_color_2");
	addBlend(variables, "/shared_owner/blend_fat");

	EXPECT_EQ(ArmorObjectMenuComponent::getColorVariable(variables), "/private/index_color_1");
}

TEST(ArmorColorMenuTest, OneColourIsUsed) {
	Variables variables;
	addColor(variables, "/private/index_color_2");
	addBlend(variables, "/shared_owner/blend_fat");

	EXPECT_EQ(ArmorObjectMenuComponent::getColorVariable(variables), "/private/index_color_2");
}

TEST(ArmorColorMenuTest, BlendIsNeverAColour) {
	Variables variables;
	addBlend(variables, "/shared_owner/blend_fat");
	addBlend(variables, "/shared_owner/blend_skinny");

	EXPECT_TRUE(ArmorObjectMenuComponent::getColorVariable(variables).isEmpty());
}

TEST(ArmorColorMenuTest, NoVariables) {
	Variables variables;

	EXPECT_TRUE(ArmorObjectMenuComponent::getColorVariable(variables).isEmpty());
}
