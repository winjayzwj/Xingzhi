import React, { useId } from 'react';
import { habitColorHex, habitColors } from './habit-colors.js';

// Every miniature is lit from the upper left. The three materials belong to
// the object itself, so the same drawings can sit on light or dark surfaces.
const materials = {
  book: {
    face: ['#e5d8f4', '#bd9cda', '#9873bc'],
    edge: ['#ab86c8', '#8461a2', '#684781'],
    trim: ['#fff9e8', '#f2e6ce', '#cdb9a5'],
  },
  walk: {
    face: ['#e3f1dd', '#a1ceb5', '#6da695'],
    edge: ['#b1d4c4', '#81ad9c', '#568579'],
    trim: ['#fffdf1', '#ebe5d2', '#c7c5af'],
  },
  water: {
    face: ['#f2fcff', '#d0e9f0', '#8eb8cf'],
    edge: ['#bedfeb', '#92bfd4', '#6b99b7'],
    trim: ['#cff2f5', '#94cedc', '#74aabd'],
  },
  journal: {
    face: ['#ffe6d9', '#edb19a', '#d78c79'],
    edge: ['#e7b29c', '#c48676', '#a46c5e'],
    trim: ['#fff9e7', '#eee3cc', '#d4c4a7'],
  },
  food: {
    face: ['#ffeed0', '#efd6ac', '#d8b489'],
    edge: ['#dfa77c', '#c58769', '#a77057'],
    trim: ['#fff7e6', '#f6e5c9', '#debc99'],
  },
  phone: {
    face: ['#e6efe6', '#c0d9d1', '#8eb4ae'],
    edge: ['#b1c6c0', '#88a9a4', '#638780'],
    trim: ['#e9dff8', '#c5b7dc', '#9a86b8'],
  },
  leaf: {
    face: ['#d4e6ae', '#9fbc82', '#708e68'],
    edge: ['#93b68b', '#709b76', '#4c7961'],
    trim: ['#f7dbbc', '#deb294', '#bb8b76'],
  },
  quota: {
    face: ['#f2fcfa', '#d1e7e3', '#9abbbd'],
    edge: ['#e2d4eb', '#b8a2cc', '#9078a6'],
    trim: ['#ffe6ae', '#e6c389', '#caa164'],
  },
};

// Precompute the material highlights and shadows in sRGB for older WebKit.
function mixWithGray(hex, gray, amount) {
  const channels = hex.slice(1).match(/../g).map(pair => {
    const base = Number.parseInt(pair, 16);
    return Math.round(base + (gray - base) * amount);
  });
  return 'rgb(' + channels.join(',') + ')';
}

const finishes = new Map(habitColors.map(([, , hex]) => [hex, {
  face: [mixWithGray(hex,255,.55), hex, mixWithGray(hex,0,.18)],
  edge: [hex, mixWithGray(hex,0,.24), mixWithGray(hex,0,.38)],
}]));

function SurfaceGradient({ id, stops }) {
  return <linearGradient id={id} x1="12%" y1="0%" x2="85%" y2="100%">
    <stop stopColor={stops[0]}/><stop offset=".62" stopColor={stops[1]}/>
    <stop offset="1" stopColor={stops[2]}/>
  </linearGradient>;
}

function Book({ face, edge, trim }) {
  return <>
    <path fill={edge} d="M9 41 28 11q1-2 4-1l30 9q3 1 2 4l-1 7-18 30q-2 3-5 2l-28-9q-4-1-4-5z"/>
    <path fill={trim} d="m12 44 30 9 20-32 .7 7-19 31q-1 1-3 .5l-28-9q-1.5-.5-.7-2z"/>
    <path stroke="#b4a18d" strokeWidth=".85" opacity=".55" fill="none" d="m45 55 15-24m-16 26 15-24m-45 15 25 8"/>
    <path fill={face} d="M9.5 41 28 10.5q1.5-2.2 4.4-1.5l29.2 8.9q2.9.9 1.3 3.5l-19 31q-.9 1.5-3.4.8L11 44.6q-2.9-.8-1.5-3.6z"/>
    <path fill={edge} d="m28.5 10.2 5.1.2L13.2 45l-2.2-.6q-2.9-.8-1.5-3.4z"/>
    <path fill="none" stroke="#fff7ff" strokeWidth="1.15" opacity=".71" d="m34 11.5 25.4 7.7q2.6.8 1.4 2.9M14.6 42.9l17.6-29.6"/>
    <path fill="#e7c18a" d="m47 47.5 4.3-7.2 1 .3.3 8.9-3.2-.7-2.2 3.8z"/>
    <path fill="#f6e1b5" d="M35.9 26.6 46 29.7l-1 1.6-10.1-3.1z"/>
    <path fill="#f3dbaf" d="m36.5 30.4 5.5 1.7-.6 1-5.5-1.7z"/>
  </>;
}

function Shoe({ face, edge, trim }) {
  return <>
    <path fill={trim} d="m7 39 23 3.4 27.2 4.2q7.3.8 9 4.3l-.3 4.3q-.8 4.8-10.4 5.1-7 .2-13.6-2.2L12 49.6q-6.5-2-6-6.6z"/>
    <path fill="#abae97" opacity=".6" d="M6.6 44.4q1.1 2.1 6.3 3.5L44.2 57q14.5 4.1 21.8-1.7-1.4 4.4-10.7 4.9-7.2.1-13.6-2.1L12 49.5q-5.2-1.3-5.4-5.1z"/>
    <path fill={face} d="M8 42q-.8-7.4 1.9-16.3l2.8-6.6q.9-2 2.9-.9l8.9 5.1 5.7-4 6.6 4q1.4 1 .9 3.5l-.2 2.8q4.7 6.4 12.2 10.5 4.2 2.5 11 4.8 5.4 2.3 5.5 5.4.4 3.4-5.8 4.3-5.6 1-13-1L12 46.2Q8.2 45 8 42z"/>
    <path fill={edge} d="M12 20.5q.7-2.8 3-1.6l9.5 5.3 5.4-3.1 3.4 2.5q-5.6 6.5-10.4 5.3-6-.6-10.9-8.4z"/>
    <path fill="#eaf4e4" d="m26.4 25.6 2.5-6.4q.7-1.7 2.5-.9l5.6 3.6q1.2.8 1.1 2.3l-.9 6.3z"/>
    <path fill={edge} opacity=".84" d="m12.8 22.5 5 5.3-3.3 15.9-4.1-1.3q-1.6-.6-1.4-3.1z"/>
    <path fill="#faf8e7" d="m18.9 36.2 3.9-2.7 3.9 3.5 10.6 1.2 4.8 3.4-13.3 1.3q-4.3.3-6.7-2.7z"/>
    <path fill="none" stroke="#689682" strokeWidth="1.1" opacity=".72" d="m37 30.6-4.5 5.1q7.5 6.5 16.6 9.2m1-3.6q-4.7 3.9-4.4 7.4"/>
    <g fill="none" strokeLinecap="round">
      <path stroke="#709c8c" strokeWidth="3.2" d="m31 29.2 5.5-1.8m-2.2 5.3 5.4-2m-2.1 5.1 5-1.9"/>
      <path stroke="#f9f6e5" strokeWidth="2.5" d="m31 28.5 5.6-1.9m-2.3 5.5 5.4-2m-2.1 5.2 5-1.9"/>
      <path stroke="#fffcee" strokeWidth="1.4" d="m10.5 43.8 34.1 9.7q12.1 3.7 19.3.4"/>
    </g>
  </>;
}

function GlassOfWater({ face, edge, trim }) {
  return <g transform="rotate(7 36 35)">
    <path fill={edge} d="M16 17q.2-7.5 20-7.6T56 17L51 53q-.7 7-15 7T21 53z"/>
    <path fill={face} d="M18.2 17.5q.2-5.4 18-5.4t17.8 5.4l-4.6 35q-.6 4.9-13.4 5t-13.2-5z"/>
    <path fill={trim} d="M20.5 31q5 4.1 15.8 4.1 10.7 0 16.2-4l-3.6 21q-1.1 4.1-12.6 4.2-11.6-.2-12.6-4.3z"/>
    <ellipse fill="#c9edf0" cx="36.4" cy="31" rx="15.9" ry="4.6"/>
    <path fill="none" stroke="#f3fffc" strokeWidth="1" d="M21.4 30.7q2.4-3.2 11.3-3.6m-6.4 7q12.4 3.4 24.7-1.3"/>
    <ellipse fill={face} cx="36.1" cy="16.2" rx="19.6" ry="6.7"/>
    <ellipse fill={edge} cx="36.2" cy="16.3" rx="17.3" ry="4.6"/>
    <path fill="#d9eef3" d="M20.6 17.9q3.5-3.1 15.7-3.2 11.7.1 15.6 3-4.3 2.8-15.6 3.1-12.4-.3-15.7-2.9z"/>
    <path fill="none" strokeLinecap="round" stroke="#fff" opacity=".9" strokeWidth="2.3" d="m21.5 23.2 1.2 8.2m1 5.7 1.7 12.2"/>
    <path fill="none" stroke="#efffff" opacity=".82" strokeLinecap="round" strokeWidth="1.2" d="m51 25.3-2.9 23.1m-21.7 5.5q5.6 2.4 12.5 1.7"/>
  </g>;
}

function Journal({ face, edge, trim }) {
  return <>
    <path fill={edge} d="m10.4 43.2 16.5-32.6q1.1-2.1 3.4-1.4l27 8.3q2.8.8 2.5 4.4l-.6 4.5-16.7 31.5q-1.5 2.5-4 1.8L12 51.2q-3.1-.9-2.5-4.1z"/>
    <path fill={trim} d="m11.6 45.2 28.6 8.9 17.9-32.7-.1 3.9-16.2 31.5q-1 1.4-3.6.6l-26.7-8z"/>
    <path fill={face} d="m10.3 42.9 16.6-32.4q1-2 3.3-1.4l27.2 8.2q2.4.9 1.2 3.3L41.8 53.1q-1 1.6-3.1 1l-26.8-8.4q-2.5-.8-1.6-2.8z"/>
    <path fill="none" stroke="#fff3e1" opacity=".88" d="m32 11.5 23 7q1.9.4 1.3 2.4"/>
    <path fill="#fff0d9" d="m33 23.1 15.4 4.6-4 7.5-15.4-4.7z"/>
    <path fill="none" opacity=".8" stroke="#c08574" d="m34.2 26 9.7 3m-10.7-.8 6.2 1.9"/>
    {[0, 1, 2, 3, 4].map(i => <g key={i} transform={'translate('+(-i*3.5)+' '+(i*6.7)+')'}>
      <ellipse cx="29.2" cy="13.7" rx="1.7" ry="1.4" fill="#b48174"/>
      <path d="M29.2 13.8q.1-4.2-3.4-4.9-3.2-.5-3.8 2.8" fill="none" stroke="#997f77" strokeWidth="2.6" strokeLinecap="round"/>
      <path d="M28.7 12.5q-.4-2.8-3-3.1-1.9-.2-2.8 1.4" fill="none" stroke="#f5ebe3" strokeWidth="1.2" strokeLinecap="round"/>
    </g>)}
    <g transform="rotate(26 55 40)">
      <path fill="#e5b372" d="M53.1 22h4.4v31.5L55.3 60l-2.2-6.5z"/>
      <path fill="#f9d698" d="M53.1 22.5h1.9v31h-1.9z"/>
      <path fill="#f7dfb8" d="m53.1 53.4 2.2.7 2.2-.7-2.2 6.6z"/>
      <path fill="#665869" d="m54.7 58.3.6 1.7.6-1.7z"/>
      <path fill="#d39499" d="M53.1 22.4v-2q.1-1.3 2.2-1.3t2.2 1.3v2z"/>
      <path fill="#dcdbca" d="M53.1 21.8h4.4v2.6h-4.4z"/>
    </g>
  </>;
}

function Takeout({ face, edge, trim }) {
  return <>
    <path fill={face} d="m9 30.8 26.3-12.5L62.1 29l-4.7 23.9-18 8.3q-1.6.8-3.7.1L13.4 52z"/>
    <path fill={edge} d="m37 42.6 25.1-13.5-4.8 23.8-18 8.4q-1.1.5-2.3.4z"/>
    <path fill="#edc791" d="m13 36.8 22.4 8.3 1.3 14-1.4-.2-20.5-7.3z"/>
    <path fill={edge} d="M7.3 28.5 32 14.1q1.6-.9 3.7-.4l27.8 8.8q2 .6 1.9 2.9l-.4 4.2-25.4 14.3q-1.8.9-3.6.3L8 34.5q-1.5-.5-1.4-2.1z"/>
    <path fill={trim} d="m7.7 28.4 24.8-14.2q1.2-.7 3.4-.1l27.5 8.6q2.6.8.8 2.2L39.2 39q-1.2.7-3 .1L8.2 30q-1.8-.5-.5-1.6z"/>
    <path fill={face} d="m12.3 27.5 20.5-11.4q1.3-.7 2.4-.3l23.6 7.4-21 12q-1.1.6-2.5.1z"/>
    <path fill="#b5c8a0" d="m20.8 20.7 5.8-3.3 32.9 10.5-5.9 3.4z"/>
    <path fill="#8f9f80" d="m53.6 31.3 5.9-3.4-.4 4.4-5.9 3.2z"/>
    <path fill="none" stroke="#fff0da" strokeWidth="1.05" d="m9.7 30 25.8 8.3q1.6.5 2.9-.2m-23.5 11.2 19.8 7.4"/>
  </>;
}

function Phone({ face, edge, trim }) {
  return <g transform="matrix(.92 .27 -.36 .87 27 5)">
    <rect x="0" y="4" width="38" height="58" rx="7" fill={edge}/>
    <rect x="0" width="38" height="58" rx="7" fill={face}/>
    <rect x="3.1" y="3" width="31.7" height="51.8" rx="4.5" fill="#687c80"/>
    <rect x="4.4" y="4.4" width="29.1" height="49.1" rx="3.4" fill={trim}/>
    <path fill="#eee4f5" opacity=".5" d="m4.4 34.2 29.1-20.1v6L4.4 40.3zm0 9.7 29.1-20.1v2L4.4 46z"/>
    <rect fill="#78848a" x="13.5" y="5.6" width="11" height="2.7" rx="1.3"/>
    <circle cx="18.9" cy="28.8" r="9" fill="#87779c" opacity=".65"/>
    <path fill="#fff4eb" d="M16.5 24.9q0-.7.7-.3l6.3 4q.6.4 0 .8l-6.3 3.8q-.7.5-.7-.3z"/>
    <rect x="14.1" y="50.1" width="9.5" height="1.1" rx=".55" fill="#fff0fa" opacity=".9"/>
    <path d="M2 10V7q0-4.9 5-4.9h21.8" fill="none" stroke="#fff" strokeWidth="1.1" opacity=".77"/>
    <path d="M37.7 14.3v8.2" stroke="#6c908a" strokeWidth="1.2" strokeLinecap="round"/>
  </g>;
}

function Plant({ face, edge, trim }) {
  return <>
    <path fill={trim} d="M18 41q1.2-6.2 16.2-6.3 16.3 0 17.2 6.2l-4.7 14.7q-1.8 4.4-12 4.6-10.3-.2-12.7-4.5z"/>
    <ellipse fill="#f7dec2" cx="34.5" cy="41.2" rx="16.5" ry="5.9"/>
    <ellipse fill="#a1947f" cx="34.4" cy="41.6" rx="13.6" ry="3.5"/>
    <path stroke="#749574" strokeWidth="2.3" strokeLinecap="round" fill="none" d="M34.1 41.5q.4-14.6 7.4-25.4m-6.3 16.2q-3.9-4.4-10.3-7.5"/>
    <path fill={face} d="M36 29.7q-4.7-15.5 17.7-20.2-.2 18.2-17.7 20.2z"/>
    <path fill={edge} d="M33.3 32q-16.5.3-19.5-14.2 15.7-.8 19.5 14.2z"/>
    <path fill="none" stroke="#eff0c5" strokeWidth="1.1" opacity=".8" d="m38 26.7 11.1-12.4m-19 15.7-11.8-9.6"/>
    <path fill="none" stroke="#f9e7ce" strokeWidth="1.4" strokeLinecap="round" d="m22.5 46.2 2.4 8.3"/>
  </>;
}

function Hourglass({ face, edge, trim }) {
  return <g transform="rotate(9 36 35)">
    <path fill={face} stroke="#9cbabc" strokeWidth=".9" d="M20 15.6q.4 12.2 12.6 19.4 1.6 1 0 2.2Q19.7 45.6 20 54.6q15.3 9 31.9 0-.5-11-13.3-17.3-1.5-1.1 0-2.2 13.4-8.5 13.4-19.6z"/>
    <path fill={trim} d="M23 22.7q13.2 4.7 25.4 0-2.6 6.1-11.3 11.8-1 .8-1.1 3.4h-.8q.1-2.8-1-3.4-7.8-5.1-11.2-11.8zm-.4 31.3q4.3-1.1 11.6-6.7 1.6-1.4 3.3.1 6.6 5.5 12.4 6.6-10.8 6.2-27.3 0z"/>
    <path fill="none" stroke="#fff" strokeWidth="1.6" strokeLinecap="round" d="M23.9 18.6q.4 4.9 4.3 9m-3.7 23.6q1.2-4.4 4.8-7.8"/>
    <path fill={edge} d="M16.1 12.7q1.6-5.2 20.3-5.2 18.4 0 19.5 5.4v3.9Q54.5 22 36 22q-18.3 0-19.9-5.5zm-.1 40q2.7 5 20 5.3 17.7 0 20-5.1v4q-2.4 6.4-19.9 6.4-17.8.1-20.1-6.3z"/>
    <ellipse cx="36" cy="12.7" rx="19.8" ry="5.6" fill="#daccdf"/>
    <path fill="none" stroke="#f5edf5" opacity=".8" d="M18.3 12.5q2.3-3.5 17-3.7"/>
  </g>;
}

const drawings = {
  book: Book, walk: Shoe, water: GlassOfWater, journal: Journal,
  food: Takeout, phone: Phone, leaf: Plant, quota: Hourglass,
};

export function HabitObject({ name, size = 64, colorToken }) {
  const id = 'habit-object-' + useId().replace(/[^a-zA-Z0-9_-]/g, '');
  const key = Object.prototype.hasOwnProperty.call(drawings, name) ? name : 'leaf';
  const Drawing = drawings[key];
  const finish = finishes.get(habitColorHex(colorToken, null));
  const palette = {...materials[key]};
  if (finish) {
    if (key === 'leaf' || key === 'quota' || key === 'phone') {
      // Pot, sand and screen carry the colour while the physical casing stays intact.
      palette.trim = finish.face;
    } else {
      palette.face = finish.face;
      palette.edge = finish.edge;
    }
  }
  return <svg className="habit-object" width={size} height={size} viewBox="0 0 72 72"
    fill="none" aria-hidden="true" focusable="false">
    <defs>
      {Object.entries(palette).map(([surface, stops]) =>
        <SurfaceGradient key={surface} id={id+'-'+surface} stops={stops}/>)}
      <radialGradient id={id+'-shadow'}>
        <stop stopColor="#746371" stopOpacity=".35"/>
        <stop offset=".53" stopColor="#776978" stopOpacity=".19"/>
        <stop offset="1" stopColor="#796a7b" stopOpacity="0"/>
      </radialGradient>
    </defs>
    <ellipse cx="38.5" cy="58.7" rx="26.8" ry="6.1" fill={'url(#'+id+'-shadow)'}/>
    <Drawing face={'url(#'+id+'-face)'} edge={'url(#'+id+'-edge)'} trim={'url(#'+id+'-trim)'}/>
  </svg>;
}
