# Local build of sandwichfarm/hyprexpo. See THIRD_PARTY_NOTICES.md.
out ?= build
CXXFLAGS := -std=c++23 -fPIC -fno-gnu-unique -O2 -Wno-narrowing
CPPFLAGS := -DHYPREXPO_VERSION='"$(shell cat VERSION)"' $(shell pkg-config --cflags hyprland hyprgraphics pixman-1 libdrm pangocairo libinput libudev wayland-server xkbcommon lua)
LDLIBS := $(shell pkg-config --libs hyprgraphics pangocairo xkbcommon lua)
objects := $(patsubst src/%.cpp,$(out)/%.o,$(wildcard src/*.cpp))

$(out)/hyprexpo.so: $(objects)
	$(CXX) -shared -o $@ $^ $(LDLIBS)

$(out):
	mkdir -p "$@"

$(out)/%.o: src/%.cpp $(wildcard src/*.hpp) VERSION Makefile | $(out)
	$(CXX) $(CPPFLAGS) $(CXXFLAGS) -c $< -o $@
