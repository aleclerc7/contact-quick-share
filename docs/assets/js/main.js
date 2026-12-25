/* Contact Quick Share — progressive enhancements (theme toggle, mobile nav, lightbox) */
(function () {
  'use strict';

  var root = document.documentElement;
  var themeBtn = document.querySelector('.theme-toggle');
  var menuBtn = document.querySelector('.menu-toggle');
  var mobileNav = document.getElementById('mobile-nav');

  var THEME_META = {
    auto: {
      tooltip: 'Auto (system)',
      label: 'Theme: Auto (follow system)'
    },
    light: {
      tooltip: 'Light',
      label: 'Theme: Light'
    },
    dark: {
      tooltip: 'Dark',
      label: 'Theme: Dark'
    }
  };

  function savedMode() {
    var explicit = root.getAttribute('data-theme');
    return explicit === 'light' || explicit === 'dark' ? explicit : 'auto';
  }

  function osPrefersLight() {
    return !!(window.matchMedia && window.matchMedia('(prefers-color-scheme: light)').matches);
  }

  function nextMode(current) {
    var osLight = osPrefersLight();
    if (current === 'auto') {
      return osLight ? 'dark' : 'light';
    }
    if (osLight) {
      return current === 'dark' ? 'light' : 'auto';
    }
    return current === 'light' ? 'dark' : 'auto';
  }

  function syncThemeButton(mode) {
    if (!themeBtn) return;
    var meta = THEME_META[mode] || THEME_META.auto;
    themeBtn.setAttribute('data-tooltip', meta.tooltip);
    themeBtn.setAttribute('title', meta.label);
    themeBtn.setAttribute('aria-label', meta.label);
  }

  function applyTheme(mode) {
    if (mode === 'light' || mode === 'dark') {
      root.setAttribute('data-theme', mode);
      try {
        localStorage.setItem('cqs-theme', mode);
      } catch (_) {}
    } else {
      root.removeAttribute('data-theme');
      try {
        localStorage.removeItem('cqs-theme');
      } catch (_) {}
    }
    syncThemeButton(mode);
  }

  syncThemeButton(savedMode());

  if (themeBtn) {
    themeBtn.addEventListener('click', function () {
      applyTheme(nextMode(savedMode()));
    });
  }

  if (menuBtn && mobileNav) {
    menuBtn.addEventListener('click', function () {
      var expanded = menuBtn.getAttribute('aria-expanded') === 'true';
      menuBtn.setAttribute('aria-expanded', String(!expanded));
      mobileNav.hidden = expanded;
    });

    mobileNav.addEventListener('click', function (event) {
      if (event.target && event.target.closest('a')) {
        menuBtn.setAttribute('aria-expanded', 'false');
        mobileNav.hidden = true;
      }
    });
  }

  // Screenshot lightbox
  var lightbox = document.getElementById('lightbox');
  var lightboxImg = document.getElementById('lightbox-img');
  var lightboxCaption = document.getElementById('lightbox-caption');
  var lightboxClose = lightbox ? lightbox.querySelector('.lightbox-close') : null;
  var lastFocused = null;

  function closeLightbox() {
    if (!lightbox || lightbox.hidden) return;
    lightbox.hidden = true;
    document.body.style.overflow = '';
    if (lastFocused && typeof lastFocused.focus === 'function') {
      lastFocused.focus();
    }
  }

  if (lightbox && lightboxImg && lightboxCaption) {
    document.querySelectorAll('.shot-trigger').forEach(function (trigger) {
      trigger.addEventListener('click', function () {
        var src = trigger.getAttribute('data-shot-src');
        var caption = trigger.getAttribute('data-shot-caption') || '';
        var img = trigger.querySelector('img');
        if (!src) return;

        lastFocused = trigger;
        lightboxImg.src = src;
        lightboxImg.alt = img ? img.alt : caption;
        lightboxCaption.textContent = caption;
        lightbox.hidden = false;
        document.body.style.overflow = 'hidden';
        if (lightboxClose) lightboxClose.focus();
      });
    });

    if (lightboxClose) {
      lightboxClose.addEventListener('click', closeLightbox);
    }

    lightbox.addEventListener('click', function (event) {
      if (event.target === lightbox) {
        closeLightbox();
      }
    });

    document.addEventListener('keydown', function (event) {
      if (event.key === 'Escape') {
        closeLightbox();
      }
    });
  }
})();
