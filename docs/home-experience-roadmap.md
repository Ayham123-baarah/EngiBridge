# Approved Home experience roadmap
Phase 1: four-slide Hero (manual navigation, swipe, six-second autoplay, hover/focus/manual pause, reduced-motion support), shared hover wrapper for navigation, product cards, product actions and category/store tiles; unified four-item previews at wide desktop; full-card navigation.
The marketplace slide uses the existing local workbench image. Other slides use local vector/icon illustrations until dedicated artwork is approved. Projects and AI are previews; Community is explicitly coming soon. No external image dependency, parallax, new packages or database changes.
Phase 2: AI tools cards, page transitions, scroll reveal, skeleton loading, animated real counters, shared toasts and back-to-top. Preserve outer right scrollbars and accessibility.
Phase 3: actual persisted favorites and component comparison, integrated with profiles and catalog, no decorative/inactive controls.
Phase 4: live latest projects after implementing projects. Final branding, dark mode, profile toggle/crop, mobile and performance review remain deferred.
Validate every phase before moving to the next. No parallax.

Phase 2A implementation: replace generic hero icons with original local engineering vector artwork (photographic assets deferred), four accessible AI preview cards, static Home loading skeleton, optional shared Back to top enabled on Home, and short reduced-motion-aware shell navigation fade. No parallax. Phase 2B remaining: scroll reveal, animated real counters, shared toast treatment, extend loading/back-to-top to additional screens where appropriate. Validate Phase 2A before proceeding.

Phase 2B: viewport-triggered one-time Home section reveal, real account counters, reusable notifications for listing/profile/contact actions, static list/account/catalog loading placeholders, shared back-to-top overlay on Home, Marketplace browse, listings, editor and profiles; image-only hover zoom. No new dependencies, no database changes, no parallax. Favorites and comparison still require separate functional work. Keep profile toggle and final branding deferred.

Hero refinement: remove visible bottom controls and restore taller full-height photo panels; preserve original workbench asset. Autoplay, hover/focus pause, keyboard arrows, swipe and accessibility actions remain. New local assets hero-projects.webp, hero-ai.webp, hero-community.webp are delivered separately as a WebP archive; vector fallback remains until assets are installed. No parallax.
