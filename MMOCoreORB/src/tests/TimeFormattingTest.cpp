#include "gtest/gtest.h"
#include "system/lang/Time.h"

TEST(TimeFormattingTest, IncludesNanosecondsAndTimezone) {
	Time time(static_cast<uint32>(0));
	time.addNanoTime(123456789);

	time_t epoch = 0;
	struct tm local;
#ifndef PLATFORM_WIN
	ASSERT_NE(localtime_r(&epoch, &local), nullptr);
#else
	auto localTime = localtime(&epoch);
	ASSERT_NE(localTime, nullptr);
	local = *localTime;
#endif
	char timezone[32] = {};
	strftime(timezone, sizeof(timezone), "%z", &local);

	String expected = time.getFormattedTimeShort() + ".123456789" + timezone;
	EXPECT_EQ(expected, time.getFormattedTimeFull());
	EXPECT_EQ(19, time.getFormattedTimeShort().length());
}
