# Glossary

- **Visual interview**: an interview whose questions are shown on a browser page instead of
  only in the conversation. It is a capability of the host, with the conversation as its
  degraded path.
- **Page**: the browser page of a visual interview. One per agent session, served by a local
  server, never saved: the record stays in Markdown.
- **Conversation**: where the agent and the person already talk (a terminal, a chat). Every
  question is written there too, and an answer typed there counts.
- **Sequence of questions**: several questions asked in a row by a skill that interviews. A
  sequence goes to the page.
- **Single confirmation**: one short question outside an interview, such as a hand-off offer.
  It stays in the conversation.
- **Closing**: the summary of what changed plus the hand-off confirmation that ends an
  interview. It is the one single confirmation that goes to the page, when a page is open.
- **Recap**: the summary of decisions the agent writes from the Markdown record when a page
  starts from scratch. It is not the original conversation.
- **Check-in**: the periodic contact an open tab makes with the server. It is how the agent
  knows a browser loaded the page, and it keeps the server alive.
- **Held answer**: an answer given on the page while the agent is not waiting. The server
  keeps it until the agent fetches it.
