#include "gtest/gtest.h"
#include "conf/ConfigManager.h"
#include "templates/appearance/ComponentAppearanceTemplate.h"

#include <string>

// Component appearances (.cmp) list their parts by file. Lit lamps include a particle effect
// (appearance/pt_light_indoor_glow.prt); the server builds no geometry for particles, so such parts
// must be skipped without the "AppearanceTemplate not found" warning that real missing meshes get.

namespace {
std::string chunk(const std::string& tag, const std::string& contents) {
	uint32 size = contents.size();
	std::string result = tag;
	for (int i = 3; i >= 0; --i)
		result += static_cast<char>((size >> (8 * i)) & 0xff);
	return result + contents;
}

std::string form(const std::string& tag, const std::string& contents) {
	return chunk("FORM", tag + contents);
}

std::string componentFile(const std::string& partFile) {
	std::string appearance = form("APPR", form("0003",
			form("NULL", "") + form("NULL", "") + form("HPTS", "")
			+ form("FLOR", chunk("DATA", std::string(1, '\0')))));
	std::string radar = form("RADR", chunk("INFO", std::string(4, '\0')));
	std::string part = chunk("PART", partFile + std::string(1, '\0') + std::string(48, '\0'));
	return form("CMPA", form("0005", appearance + radar + part));
}

struct ParseResult {
	int components = 0;
	std::string consoleWarnings;
};

ParseResult parseComponent(const std::string& partFile) {
	// TemplateManager reads the archive list from the config the first time it is used.
	EXPECT_TRUE(ConfigManager::instance()->loadConfigData());

	std::string data = componentFile(partFile);
	IffStream stream;
	EXPECT_TRUE(stream.parseChunks(reinterpret_cast<uint8*>(&data[0]), data.size(), "test.cmp"));

	ParseResult result;
	Logger::console.setLoggerCallback([&result](Logger::LogLevel level, const char* message) -> int {
		if (level == Logger::LogLevel::WARNING)
			result.consoleWarnings += std::string(message) + "\n";

		return Logger::CallbackResult::DONTLOG;
	});

	ComponentAppearanceTemplate component;
	try {
		component.readObject(&stream);
	} catch (Exception& e) {
		ADD_FAILURE() << "readObject threw: " << e.getMessage().toCharArray();
	} catch (...) {
		ADD_FAILURE() << "readObject threw a non-engine exception";
	}

	Logger::console.clearLoggerCallback();

	result.components = component.getComponents().size();
	return result;
}
}

TEST(ComponentAppearanceTemplateTest, SkipsParticlePartsWithoutWarning) {
	ParseResult result = parseComponent("appearance/pt_test_component_glow.prt");

	EXPECT_EQ(0, result.components);
	EXPECT_EQ("", result.consoleWarnings);
}

TEST(ComponentAppearanceTemplateTest, SkipsParticlePartsWithoutAppearancePrefixWithoutWarning) {
	ParseResult result = parseComponent("pt_test_component_glow.PRT");

	EXPECT_EQ(0, result.components);
	EXPECT_EQ("", result.consoleWarnings);
}

TEST(ComponentAppearanceTemplateTest, StillWarnsAboutMissingMeshParts) {
	ParseResult result = parseComponent("appearance/mesh/test_component_missing.msh");

	EXPECT_EQ(0, result.components);
	EXPECT_NE(std::string::npos, result.consoleWarnings.find(
			"AppearanceTemplate not found:appearance/mesh/test_component_missing.msh"));
}
