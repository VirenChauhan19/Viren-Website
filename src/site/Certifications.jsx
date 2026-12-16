import { certifications } from '../data/content.js'
import './experience.css'

export default function Certifications() {
  return (
    <section className="career-honors certifications" aria-labelledby="certifications-title">
      <header>
        <span className="kicker">Certifications</span>
        <h2 id="certifications-title">Claude Academy</h2>
        <p>Issued by Anthropic</p>
      </header>
      <div className="career-honors-list">
        {certifications.map(({ title, issued, id }) => (
          <article key={id}>
            <span className="career-honor-season">Issued {issued}</span>
            <h3>{title}</h3>
            <p>Credential ID <code>{id}</code></p>
          </article>
        ))}
      </div>
    </section>
  )
}
