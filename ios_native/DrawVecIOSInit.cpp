extern "C" void drawvec_ios_bootstrap(void);

__attribute__((constructor))
static void drawvec_ios_auto_init(void) {
	drawvec_ios_bootstrap();
}
