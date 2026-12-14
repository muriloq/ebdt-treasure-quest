/*var instance = new vidbg('#video', {
    mp4: 'assets/video/video.mp4', // URL or relative path to MP4 video
    webm: 'assets/video/video.webm', // URL or relative path to webm video
    overlay: false, // Boolean to display the overlay or not
}, {
    autoplay: true,
    controls: false,
    loop: true,
    muted: true,
    playsInline: true
})*/

var swiper = new Swiper('.swiper-container', {
    slidesPerView: 1,
    spaceBetween:0,
    // init: false,
    pagination: {
      el: '.swiper-pagination',
      clickable: true,
    },
    breakpoints: {
      640: {
        slidesPerView: 2,
        spaceBetween: 0,
      },
      768: {
        slidesPerView: 3,
        spaceBetween: 0,
      },
      1024: {
        slidesPerView: 3,
        spaceBetween: 0,
      },
      1220: {
        slidesPerView: 4,
        spaceBetween: 0,
      },
      1440: {
        slidesPerView: 5,
        spaceBetween: 0,
      },
    }
  });

  var swiper = new Swiper('.swiper-container2', {
    slidesPerView: 1,
    spaceBetween:0,
    // init: false,
    pagination: {
      el: '.swiper-pagination',
      clickable: true,
    },
    breakpoints: {
      640: {
        slidesPerView: 2,
        spaceBetween: 0,
      },
      768: {
        slidesPerView: 3,
        spaceBetween: 0,
      },
      1024: {
        slidesPerView: 3,
        spaceBetween: 0,
      },
      1220: {
        slidesPerView: 4,
        spaceBetween: 0,
      },
      1440: {
        slidesPerView: 5,
        spaceBetween: 0,
      },
    }
  });

  const lightbox = GLightbox({});
