'use strict';

const choices = [...document.querySelectorAll('.strip button')];
const frames = [...document.querySelectorAll('.scenes figure')];
choices.forEach((button, index) => {
  button.addEventListener('click', () => {
    frames.forEach((frame, i) => {
      frame.hidden = i !== index;
      choices[i].setAttribute('aria-pressed', String(i === index));
    });
  });
});

