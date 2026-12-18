import { useEffect, useRef, useState } from 'react';
import { createRoot } from 'react-dom/client';
import '@fontsource-variable/space-grotesk';
import '@fontsource-variable/jetbrains-mono';
import './styles.css';
import { content } from './content.js';
import manifest from '../../manifest.json';
import gestureList from '../../docs/screenshots/gesture-list.png';
import gestureEditor from '../../docs/screenshots/gesture-editor.png';
import jsonEditor from '../../docs/screenshots/json-editor.png';

const repository = 'https://github.com/sametcn99/omarchy-bar-scroll';
const marketplace = `https://omarchyplugins.com/plugin.html?id=${manifest.id}`;
const releaseTag = 'v' + manifest.version;
const screenshots = [gestureList, gestureEditor, jsonEditor];
const sectionIds = ['features', 'screenshots', 'install', 'uninstall'];
const commands = [
  `omarchy plugin add ${repository}.git --enable`,
  `omarchy-shell shell summon ${manifest.id} '{}'`,
  `omarchy plugin update ${manifest.id}`,
];

function App() {
  const [language, setLanguage] = useState(initialLanguage);
  const text = content[language];

  useEffect(() => {
    document.documentElement.lang = language;
    try {
      localStorage.setItem('bar-scroll-language', language);
    } catch {
      // The page also works with storage disabled.
    }
  }, [language]);

  return (
    <>
      <a className="skip-link" href="#main">{text.skip}</a>
      <header className="site-header">
        <div className="shell header-content">
          <Brand />
          <nav aria-label={language === 'tr' ? 'Ana menü' : 'Main navigation'}>
            {text.nav.map((label, index) => <a key={label} href={'#' + sectionIds[index]}>{label}</a>)}
          </nav>
          <div className="header-tools">
            <div className="language" role="group" aria-label={text.language}>
              {['en', 'tr'].map((choice) => (
                <button key={choice} type="button" lang={choice} aria-pressed={language === choice}
                  onClick={() => setLanguage(choice)}>{choice.toUpperCase()}</button>
              ))}
            </div>
            <a className="github-link" href={repository}>GitHub</a>
          </div>
        </div>
      </header>

      <main id="main">
        <section className="hero">
          <div className="shell hero-layout">
            <div className="hero-copy">
              <div className="platform"><span className="status-dot" />{text.target}<span>{releaseTag}</span></div>
              <h1>{text.hero[0]}<br /><span>{text.hero[1]}</span></h1>
              <p>{text.intro}</p>
              <div className="hero-actions">
                <a className="button button-primary" href="#install">{text.installButton}</a>
                <a className="button button-outline" href="#download">{text.downloadButton}</a>
              </div>
            </div>
            <GestureDemo labels={text.demo} />
          </div>
        </section>

        <section className="shell section features" id="features">
          <h2>{text.features.title}</h2>
          <div className="feature-grid">
            {text.features.items.map((item, index) => (
              <article className="feature" key={item.title}>
                <span className={'feature-icon icon-' + index} aria-hidden="true"><i /><i /><i /></span>
                <h3>{item.title}</h3>
                <p>{item.body}</p>
              </article>
            ))}
          </div>
          <div className="scope-strip">
            <h3>{text.features.area}</h3>
            <ul>{text.features.scopes.map((scope) => <li key={scope}>{scope}</li>)}</ul>
          </div>
        </section>

        <Screenshots labels={text.screenshots} />

        <section className="section shell install" id="install">
          <div className="install-intro">
            <h2>{text.install.title}</h2>
            <p>{text.install.requirement}</p>
            <p><a href={marketplace}>{text.install.marketplace}</a></p>
            <p>{text.install.menuNote} <a href={`${repository}#add-the-menu-shortcuts`}>{text.install.menuLink}</a>.</p>
          </div>
          <ol className="install-steps">
            {text.install.items.map((item, index) => (
              <li key={index}>
                <div className="step-heading">
                  <h3>{item.title}</h3>
                  <p>{item.note}</p>
                </div>
                <Command code={commands[index]} labels={text.install} />
              </li>
            ))}
          </ol>
        </section>

        <Uninstall labels={text.uninstall} clipboardLabels={text.install} />

        <section className="shell download" id="download">
          <div>
            <div className="download-version"><span className="status-dot" />{releaseTag}</div>
            <h2>{text.download.title}</h2>
            <p>{text.download.about}</p>
          </div>
          <div className="download-actions">
            <a className="button button-primary" href={repository + '/releases/latest'}>{text.download.release}</a>
            <a className="button button-outline" href={repository + '/archive/refs/tags/' + releaseTag + '.zip'}>{text.download.archive}</a>
            <a href={repository + '/blob/main/CHANGELOG.md'}>{text.download.changelog}</a>
          </div>
        </section>
      </main>

      <footer className="site-footer">
        <div className="shell footer-content">
          <Brand />
          <div className="footer-links">
            <a href={repository + '#readme'}>{text.footer.docs}</a>
            <a href={repository + '/issues'}>{text.footer.issues}</a>
            <a href={repository + '/blob/main/LICENSE'}>{text.footer.license}</a>
          </div>
        </div>
      </footer>
    </>
  );
}

function initialLanguage() {
  try {
    const language = localStorage.getItem('bar-scroll-language');
    if (language === 'tr' || language === 'en') return language;
  } catch {
    // Fall back to the browser language when storage is unavailable.
  }
  return navigator.language.toLowerCase().startsWith('tr') ? 'tr' : 'en';
}

function Brand() {
  return <a className="brand" href="#"><span className="brand-mark" aria-hidden="true" />Bar Scroll</a>;
}

const demoLimits = [[0, 100, 5], [1, 100, 5], [1, 5, 1]];

function GestureDemo({ labels }) {
  const [mode, setMode] = useState(0);
  const [values, setValues] = useState([55, 70, 2]);
  const surface = useRef(null);
  const [minimum, maximum, step] = demoLimits[mode];
  const value = values[mode];
  const progress = Math.round((value - minimum) / (maximum - minimum) * 20);
  const decrease = mode === 2 ? labels.previous : labels.decrease;
  const increase = mode === 2 ? labels.next : labels.increase;

  function change(direction) {
    setValues(current => current.map((entry, index) => {
      if (index !== mode) return entry;
      const fine = mode === 1 && (entry < 5 || (entry === 5 && direction < 0));
      return Math.min(maximum, Math.max(minimum, entry + direction * (fine ? 1 : step)));
    }));
  }

  useEffect(() => {
    const target = surface.current;
    function scroll(event) {
      if (document.activeElement !== target || event.deltaY === 0) return;
      event.preventDefault();
      change(-Math.sign(event.deltaY));
    }
    target.addEventListener('wheel', scroll, { passive: false });
    return () => target.removeEventListener('wheel', scroll);
  }, [mode, minimum, maximum, step]);

  function onKeyDown(event) {
    if (event.key === 'ArrowUp' || event.key === 'ArrowDown') {
      event.preventDefault();
      change(event.key === 'ArrowUp' ? 1 : -1);
    }
  }

  return (
    <div className="demo-wrap">
      <section className="demo" aria-labelledby="demo-title">
        <div className="demo-top">
          <h2 id="demo-title">{labels.title}</h2>
          <div className="demo-modes" role="group" aria-label={labels.title}>
            {labels.modes.map((label, index) => (
              <button key={index} type="button" aria-pressed={mode === index}
                onClick={() => setMode(index)}>{label}</button>
            ))}
          </div>
        </div>

        <button type="button" className="bar-surface" ref={surface} onKeyDown={onKeyDown}
          aria-describedby="demo-instructions" onClick={event => event.currentTarget.focus()}>
          <span className="workspace-chips" aria-hidden="true">
            {[1, 2, 3, 4, 5].map(number => <span className={number === values[2] ? 'current' : ''} key={number}>{number}</span>)}
          </span>
          <span className="scroll-hint"><span className="mouse-icon" aria-hidden="true" />{labels.scroll}</span>
          <span className="mock-tray" aria-hidden="true"><i /><i /></span>
        </button>

        <div className="demo-readout">
          <div className="readout-heading">
            <span>{labels.labels[mode]}</span>
            <output aria-label={labels.labels[mode]} aria-live="polite">
              {mode === 2 ? value + ' / ' + maximum : value + '%'}
            </output>
          </div>
          <div className="meter" aria-hidden="true">
            {Array.from({ length: 20 }, (_, index) => <span key={index} className={index < progress ? 'filled' : ''} />)}
          </div>
          <div className="demo-bottom">
            <p id="demo-instructions">{labels.help}</p>
            <div className="demo-adjust">
              <button type="button" onClick={() => change(-1)} aria-label={decrease} disabled={value === minimum}>−</button>
              <button type="button" onClick={() => change(1)} aria-label={increase} disabled={value === maximum}>+</button>
            </div>
          </div>
        </div>
      </section>
    </div>
  );
}

function Screenshots({ labels }) {
  const [selection, setSelection] = useState(0);
  const selected = labels.items[selection];

  return (
    <section className="showcase section" id="screenshots">
      <div className="shell showcase-layout">
        <div className="showcase-copy">
          <h2>{labels.title}</h2>
          <p>{labels.intro}</p>
          <p>{labels.shortcuts}</p>
          <div className="gallery-controls" role="group" aria-label={labels.title}>
            {labels.items.map((item, index) => (
              <button key={index} type="button" aria-pressed={selection === index}
                onClick={() => setSelection(index)}>
                <span className="gallery-marker" aria-hidden="true" />
                <span>{item.label}</span>
              </button>
            ))}
          </div>
        </div>
        <figure className="gallery">
          <div className="screenshot-stage">
            <img src={screenshots[selection]} alt={selected.alt} width="640"
              height={selection === 1 ? 450 : 660} loading="lazy" />
          </div>
          <figcaption>{selected.note}</figcaption>
        </figure>
      </div>
    </section>
  );
}

function Uninstall({ labels, clipboardLabels }) {
  return (
    <section className="section shell uninstall" id="uninstall">
      <div>
        <h2>{labels.title}</h2>
      </div>
      <ol className="install-steps">
        <li>
          <div className="step-heading">
            <h3>{labels.keep}</h3>
            <p>{labels.keepNote}</p>
          </div>
          <Command code={`omarchy plugin remove ${manifest.id}`} labels={clipboardLabels} />
        </li>
        <li>
          <div className="step-heading">
            <h3>{labels.menu}</h3>
            <p>{labels.menuFile} <code>~/.config/omarchy/extensions/omarchy-menu.jsonc</code></p>
            <p>{labels.menuEntry}</p>
            <ul className="cleanup-notes">
              <li><code>setup.plugin.bar-scroll-settings</code></li>
              <li><code>learn.bar-scroll-gestures</code></li>
            </ul>
            <p>{labels.menuNote}</p>
          </div>
        </li>
        <li>
          <div className="step-heading">
            <h3>{labels.purge}</h3>
            <p>{labels.purgeNote}</p>
          </div>
          <Command code={'rm -f -- "$HOME/.config/omarchy/bar-scroll.json"'} labels={clipboardLabels} />
          <ul className="cleanup-notes">
            <li>{labels.menuBackup} <code>omarchy-menu.jsonc.*.bak</code></li>
            <li>{labels.pluginBackup} <code>{`~/.config/omarchy/plugins/.${manifest.id}.bak.*`}</code></li>
            <li>{labels.shortcut}</li>
          </ul>
        </li>
      </ol>
    </section>
  );
}

function Command({ code, labels }) {
  const [state, setState] = useState('idle');
  const timer = useRef(null);
  const pre = useRef(null);

  useEffect(() => () => clearTimeout(timer.current), []);

  async function copy() {
    clearTimeout(timer.current);
    try {
      await navigator.clipboard.writeText(code);
      setState('copied');
    } catch {
      const range = document.createRange();
      range.selectNodeContents(pre.current);
      const selection = window.getSelection();
      selection.removeAllRanges();
      selection.addRange(range);
      setState('failed');
    }
    timer.current = setTimeout(() => setState('idle'), 2200);
  }

  return (
    <div className="command">
      <div className="command-header">
        <span>shell</span>
        <button type="button" onClick={copy}>{state === 'copied' ? labels.copied : labels.copy}</button>
      </div>
      <pre ref={pre}><code>{code}</code></pre>
      <span role="status" className={state === 'failed' ? 'copy-hint' : 'sr-only'}>
        {state === 'failed' ? labels.copyFailed : state === 'copied' ? labels.copied : ''}
      </span>
    </div>
  );
}

createRoot(document.getElementById('root')).render(<App />);
