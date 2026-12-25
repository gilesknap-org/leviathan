// What fifty years did to anything made by hand, laid over it in world space so that no two of the same piece have aged alike.
// scan_wear/wear.webp, from real rusted paint and stained concrete. R: where paint goes first, G: where stains sit, both ranked, so a
// threshold takes a known share of the surface. B: rust that ran down from the chips. A: scratches.
uniform sampler2D wear_map : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;

// How much of the paint is gone here. share: 0 to 1. y of the result: the pale rim of primer round a chip
vec2 chipped(float rank, float share) {
	float at = 1.0 - share, soft = max(fwidth(rank) * 0.7, 0.006);
	float gone = smoothstep(at - soft, at + soft, rank);
	return vec2(gone, smoothstep(at - 0.045 - soft, at - 0.015, rank) * (1.0 - gone)) * step(0.0005, share);
}
