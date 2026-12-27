// Palette values are authored as display colors. Vulkan spatial shaders
// write to a linear framebuffer while the compatibility renderer writes sRGB.
vec3 comic_albedo(vec3 ink) {
	if (OUTPUT_IS_SRGB) return ink;
	vec3 tint = max(ink, vec3(0.0));
	return mix(tint / 12.92, pow((tint + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), tint));
}
