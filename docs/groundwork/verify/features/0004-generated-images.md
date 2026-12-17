# Generated images

With an OpenAI key named in the config, a screen or a logo suggestion offered in an interview
is shown on the page as an image generated through OpenAI's image API, in place of an HTML
mockup. Without one, a screen is a static HTML mockup and a logo is SVG the agent writes.

## What exists today

Two commands of the interview server. `generate` reads a prompt on stdin, sends it to OpenAI
with the key from the variable that `openai_api_key_env` in `docs/groundwork/config.json`
names, writes the returned image into the session and registers it with the page. `image`
does the same for a file that already exists. Both print the URL to use in the question's
Markdown and `path`, the file they wrote inside the session directory. The page serves only
registered images. The file and its directory are removed when the server stops, so an image the
person wants to keep is copied from `path` to `docs/groundwork/features/NNNN-slug/images/`
before then.

The key never appears as an argument, in a log or in the conversation. With no variable
named, `generate` refuses without opening a connection, as an error (exit 1).

When generation cannot be had, `generate` exits 6 with one line on stdout,
`{"status": "unavailable", "reason": "..."}`, and shows nothing. That covers a variable that is
named but empty (no connection is opened), a call that cannot be made, an HTTP error from the
API (its message is the reason, except for a refused key, which says only that it was refused,
because the API may quote part of the key), and an answer that is not an image. The agent reads
the status, says the reason in one line (in the conversation, and on the page at the top of
the next question, with "use images" as the way back), draws as it does without a key for the
rest of the session, and does not call again until the person says "use images".

## How a person gets here

`setup` proposes `OPENAI_API_KEY` when it is set, and the person confirms; otherwise it asks
for the variable's name or "none", and says each image is a paid call. During an interview
on the page the agent runs `generate` itself, following "Mockups and images in an interview"
in `skills/_runtime/RUNTIMES.md`, and "no images" turns it off for the session.

## How an agent drives it

The suite drives `generate` against a stand-in for the API on loopback and checks the request
carried the named variable's key, that the image is served, that nothing is sent without a
named, non-empty variable, and that an error from the stand-in, a closed port, a non-image
answer and an empty variable each exit 6 with a one-line reason and leave the session's images
as they were. A real call costs money, so it is proven by hand:

```
printf 'a login screen wireframe' | python3 _runtime/interview/interview.py generate --dir <dir> --size 1024x1536
```

run from a repository whose config names a variable that is set, with the printed URL shown
in a posted question.

## Known failure modes

- The model name (`gpt-image-2.6-flare`) and the request shape were checked against OpenAI's
  documentation in December 2026. A retired model makes every call fail with OpenAI's own
  error message.
- An organization that OpenAI has not verified may be refused GPT image models.
- A call takes tens of seconds; the person waits through each one.
